import Foundation
import Combine

// MARK: - TasksViewModel

@MainActor
final class TasksViewModel: ObservableObject {
    @Published var tasks: [MomentumTask] = []
    @Published var filter: TaskFilter = .active
    @Published var searchText: String = ""
    @Published var isScheduling: Bool = false
    @Published var schedulingTaskID: UUID?
    @Published var errorMessage: String?

    private let store = PersistenceStore.shared
    private let coachService = CoachService.shared
    private let calendarService = CalendarService.shared
    private let notificationService = NotificationService.shared
    private let nlpService = NLPService.shared
    private var cancellables = Set<AnyCancellable>()

    init() {
        store.$tasks
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.applyFilter() }
            .store(in: &cancellables)

        $filter.sink { [weak self] _ in self?.applyFilter() }.store(in: &cancellables)
        $searchText.debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.applyFilter() }.store(in: &cancellables)

        applyFilter()
    }

    // MARK: - Filter

    enum TaskFilter: String, CaseIterable {
        case active = "Active"
        case overdue = "Overdue"
        case completed = "Completed"
        case all = "All"
    }

    private func applyFilter() {
        var filtered = store.tasks

        switch filter {
        case .active:    filtered = filtered.filter { !$0.isCompleted && !$0.isOverdue }
        case .overdue:   filtered = filtered.filter { $0.isOverdue }
        case .completed: filtered = filtered.filter { $0.isCompleted }
        case .all:       break
        }

        if !searchText.isEmpty {
            let q = searchText.lowercased()
            filtered = filtered.filter {
                $0.title.lowercased().contains(q) ||
                $0.tags.contains { $0.lowercased().contains(q) }
            }
        }

        tasks = filtered.sorted { $0.urgencyScore > $1.urgencyScore }
    }

    // MARK: - Create Task from Natural Language

    func createTask(from text: String) {
        guard let info = nlpService.extractTaskInfo(from: text) else {
            // Fallback: create basic task
            let task = MomentumTask(
                title: text,
                reminders: ReminderBenchmark.taskDefaults
            )
            saveTask(task)
            return
        }

        let task = MomentumTask(
            title: info.title,
            deadline: info.deadline,
            estimatedDuration: info.estimatedHours * 3600,
            priority: info.priority,
            reminders: ReminderBenchmark.taskDefaults
        )
        saveTask(task)
    }

    func saveTask(_ task: MomentumTask) {
        store.upsertTask(task)
        Task {
            await notificationService.scheduleTaskReminders(task)
        }
    }

    func deleteTask(_ task: MomentumTask) {
        // Remove calendar blocks
        for block in task.scheduledBlocks {
            if let eventID = block.calendarEventID {
                try? calendarService.deleteEvent(identifier: eventID)
            }
        }
        Task {
            await notificationService.cancelNotifications(for: "task-\(task.id.uuidString)")
        }
        store.deleteTask(id: task.id)
    }

    func toggleComplete(_ task: MomentumTask) {
        var updated = task
        updated.isCompleted.toggle()
        updated.completedAt = updated.isCompleted ? Date() : nil
        store.upsertTask(updated)
    }

    // MARK: - Smart Scheduling

    func autoSchedule(_ task: MomentumTask) async {
        isScheduling = true
        schedulingTaskID = task.id
        defer {
            isScheduling = false
            schedulingTaskID = nil
        }

        let blocks = await coachService.autoScheduleTask(task)
        guard !blocks.isEmpty else {
            errorMessage = "No free time slots found in your working hours."
            return
        }

        var updated = task
        updated.scheduledBlocks.append(contentsOf: blocks)
        store.upsertTask(updated)
    }

    func addManualBlock(_ block: TimeBlock, to task: MomentumTask) async {
        do {
            let eventID = try calendarService.saveTaskBlock(block, taskTitle: task.title)
            var updatedBlock = block
            updatedBlock = TimeBlock(id: block.id, startDate: block.startDate, endDate: block.endDate, calendarEventID: eventID)

            var updated = task
            updated.scheduledBlocks.append(updatedBlock)
            store.upsertTask(updated)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func removeBlock(_ block: TimeBlock, from task: MomentumTask) {
        if let eventID = block.calendarEventID {
            try? calendarService.deleteEvent(identifier: eventID)
        }
        var updated = task
        updated.scheduledBlocks.removeAll { $0.id == block.id }
        store.upsertTask(updated)
    }

    // MARK: - Stats

    var totalActive: Int { store.activeTasks.count }
    var totalOverdue: Int { store.overdueTasks.count }
    var completedToday: Int {
        store.tasks.filter {
            $0.isCompleted && $0.completedAt.map { Calendar.current.isDateInToday($0) } == true
        }.count
    }
}
