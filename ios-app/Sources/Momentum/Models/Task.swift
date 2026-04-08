import Foundation

// MARK: - Task Model

struct MomentumTask: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var description: String?
    var deadline: Date?
    var estimatedDuration: TimeInterval   // seconds
    var priority: Priority
    var tags: [String]
    var reminders: [ReminderBenchmark]
    var scheduledBlocks: [TimeBlock]
    var isCompleted: Bool
    var completedAt: Date?
    var source: EventSource
    var calendarEventID: String?

    init(
        id: UUID = UUID(),
        title: String,
        description: String? = nil,
        deadline: Date? = nil,
        estimatedDuration: TimeInterval = 3600,
        priority: Priority = .medium,
        tags: [String] = [],
        reminders: [ReminderBenchmark] = [],
        scheduledBlocks: [TimeBlock] = [],
        isCompleted: Bool = false,
        completedAt: Date? = nil,
        source: EventSource = .manual,
        calendarEventID: String? = nil
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.deadline = deadline
        self.estimatedDuration = estimatedDuration
        self.priority = priority
        self.tags = tags
        self.reminders = reminders
        self.scheduledBlocks = scheduledBlocks
        self.isCompleted = isCompleted
        self.completedAt = completedAt
        self.source = source
        self.calendarEventID = calendarEventID
    }

    var isOverdue: Bool {
        guard let deadline = deadline else { return false }
        return deadline < Date() && !isCompleted
    }

    var totalScheduledTime: TimeInterval {
        scheduledBlocks.reduce(0) { $0 + $1.duration }
    }

    var remainingTime: TimeInterval {
        max(0, estimatedDuration - totalScheduledTime)
    }

    var completionPercentage: Double {
        guard estimatedDuration > 0 else { return 0 }
        return min(1.0, totalScheduledTime / estimatedDuration)
    }

    var urgencyScore: Double {
        var score = 0.0
        // Priority contribution
        switch priority {
        case .critical: score += 40
        case .high: score += 30
        case .medium: score += 20
        case .low: score += 10
        }
        // Deadline urgency
        if let deadline = deadline {
            let hoursUntilDeadline = deadline.timeIntervalSinceNow / 3600
            if hoursUntilDeadline < 0 { score += 50 }       // overdue
            else if hoursUntilDeadline < 2 { score += 40 }
            else if hoursUntilDeadline < 24 { score += 25 }
            else if hoursUntilDeadline < 72 { score += 10 }
        }
        return score
    }
}

// MARK: - TimeBlock

struct TimeBlock: Identifiable, Codable, Hashable {
    let id: UUID
    var startDate: Date
    var endDate: Date
    var calendarEventID: String?

    init(id: UUID = UUID(), startDate: Date, endDate: Date, calendarEventID: String? = nil) {
        self.id = id
        self.startDate = startDate
        self.endDate = endDate
        self.calendarEventID = calendarEventID
    }

    var duration: TimeInterval { endDate.timeIntervalSince(startDate) }
}

// MARK: - ReminderBenchmark

struct ReminderBenchmark: Identifiable, Codable, Hashable {
    let id: UUID
    var offset: TimeInterval     // seconds before event (negative = before)
    var title: String
    var isEnabled: Bool

    init(id: UUID = UUID(), offset: TimeInterval, title: String, isEnabled: Bool = true) {
        self.id = id
        self.offset = offset
        self.title = title
        self.isEnabled = isEnabled
    }

    var label: String {
        let abs = abs(offset)
        if abs < 60 { return "\(Int(abs))s before" }
        if abs < 3600 { return "\(Int(abs / 60))m before" }
        if abs < 86400 { return "\(Int(abs / 3600))h before" }
        return "\(Int(abs / 86400))d before"
    }

    // Default reminder schedule
    static var defaults: [ReminderBenchmark] {
        [
            ReminderBenchmark(offset: -86400, title: "1 day before"),
            ReminderBenchmark(offset: -3600,  title: "1 hour before"),
            ReminderBenchmark(offset: -900,   title: "15 min before"),
            ReminderBenchmark(offset: -300,   title: "5 min before")
        ]
    }

    // Task-specific reminders (deadline-relative)
    static var taskDefaults: [ReminderBenchmark] {
        [
            ReminderBenchmark(offset: -604800, title: "1 week before deadline"),
            ReminderBenchmark(offset: -172800, title: "2 days before deadline"),
            ReminderBenchmark(offset: -86400,  title: "1 day before deadline"),
            ReminderBenchmark(offset: -10800,  title: "3 hours before deadline")
        ]
    }
}
