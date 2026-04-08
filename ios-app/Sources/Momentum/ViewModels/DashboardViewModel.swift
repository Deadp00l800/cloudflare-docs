import Foundation
import Combine

// MARK: - DashboardViewModel

@MainActor
final class DashboardViewModel: ObservableObject {
    @Published var todayMeetings: [Meeting] = []
    @Published var upcomingMeetings: [Meeting] = []
    @Published var activeTasks: [MomentumTask] = []
    @Published var topInsights: [CoachInsight] = []
    @Published var isSyncing: Bool = false
    @Published var greeting: String = ""

    private let store = PersistenceStore.shared
    private let syncService = SyncService.shared
    private let coachService = CoachService.shared
    private var cancellables = Set<AnyCancellable>()

    init() {
        bindStore()
        updateGreeting()
    }

    private func bindStore() {
        store.$meetings
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)

        store.$tasks
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)

        coachService.$insights
            .receive(on: RunLoop.main)
            .sink { [weak self] insights in
                self?.topInsights = Array(insights.filter { !$0.isDismissed }.prefix(5))
            }
            .store(in: &cancellables)

        syncService.$isSyncing
            .receive(on: RunLoop.main)
            .assign(to: &$isSyncing)
    }

    private func refresh() {
        todayMeetings = store.todayMeetings
        upcomingMeetings = Array(store.upcomingMeetings.prefix(10))
        activeTasks = Array(store.activeTasks.prefix(10))
    }

    func syncNow() async {
        await syncService.syncAll()
    }

    private func updateGreeting() {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 0..<12:  greeting = "Good morning"
        case 12..<17: greeting = "Good afternoon"
        default:      greeting = "Good evening"
        }
    }

    var nextMeeting: Meeting? {
        upcomingMeetings.first
    }

    var minutesToNextMeeting: Int? {
        guard let next = nextMeeting else { return nil }
        let minutes = Int(next.startDate.timeIntervalSinceNow / 60)
        return minutes > 0 ? minutes : nil
    }

    var overdueTaskCount: Int {
        store.overdueTasks.count
    }

    var todayTasksCompletionRate: Double {
        let total = activeTasks.count
        guard total > 0 else { return 1.0 }
        let done = store.tasks.filter { $0.isCompleted }.count
        return Double(done) / Double(done + total)
    }
}
