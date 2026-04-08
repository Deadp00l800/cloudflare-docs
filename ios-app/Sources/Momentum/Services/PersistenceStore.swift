import Foundation
import Combine

// MARK: - PersistenceStore
// Simple JSON-backed persistence layer. In production, replace with Core Data or CloudKit.

@MainActor
final class PersistenceStore: ObservableObject {
    static let shared = PersistenceStore()

    @Published var meetings: [Meeting] = []
    @Published var tasks: [MomentumTask] = []

    private let meetingsURL: URL
    private let tasksURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        meetingsURL = docs.appendingPathComponent("meetings.json")
        tasksURL = docs.appendingPathComponent("tasks.json")
        load()
    }

    // MARK: - Load

    private func load() {
        meetings = (try? decoder.decode([Meeting].self, from: Data(contentsOf: meetingsURL))) ?? []
        tasks = (try? decoder.decode([MomentumTask].self, from: Data(contentsOf: tasksURL))) ?? []
    }

    // MARK: - Meetings

    func upsertMeeting(_ meeting: Meeting) {
        if let idx = meetings.firstIndex(where: { $0.id == meeting.id }) {
            meetings[idx] = meeting
        } else {
            meetings.append(meeting)
        }
        saveMeetings()
    }

    func deleteMeeting(id: UUID) {
        meetings.removeAll { $0.id == id }
        saveMeetings()
    }

    func mergeMeetings(fromCalendar newMeetings: [Meeting]) {
        for meeting in newMeetings {
            // Dedup by calendar event ID or google event ID
            let exists = meetings.contains { existing in
                (existing.calendarEventID != nil && existing.calendarEventID == meeting.calendarEventID) ||
                (existing.googleEventID != nil && existing.googleEventID == meeting.googleEventID)
            }
            if !exists {
                meetings.append(meeting)
            }
        }
        saveMeetings()
    }

    private func saveMeetings() {
        try? encoder.encode(meetings).write(to: meetingsURL, options: .atomic)
    }

    // MARK: - Tasks

    func upsertTask(_ task: MomentumTask) {
        if let idx = tasks.firstIndex(where: { $0.id == task.id }) {
            tasks[idx] = task
        } else {
            tasks.append(task)
        }
        saveTasks()
    }

    func deleteTask(id: UUID) {
        tasks.removeAll { $0.id == id }
        saveTasks()
    }

    private func saveTasks() {
        try? encoder.encode(tasks).write(to: tasksURL, options: .atomic)
    }

    // MARK: - Computed Queries

    var todayMeetings: [Meeting] {
        meetings.filter { Calendar.current.isDateInToday($0.startDate) && !$0.isCompleted }
            .sorted { $0.startDate < $1.startDate }
    }

    var upcomingMeetings: [Meeting] {
        meetings.filter { $0.isUpcoming && !$0.isCompleted }
            .sorted { $0.startDate < $1.startDate }
    }

    var overdueTasks: [MomentumTask] {
        tasks.filter { $0.isOverdue }
            .sorted { $0.urgencyScore > $1.urgencyScore }
    }

    var activeTasks: [MomentumTask] {
        tasks.filter { !$0.isCompleted }
            .sorted { $0.urgencyScore > $1.urgencyScore }
    }
}
