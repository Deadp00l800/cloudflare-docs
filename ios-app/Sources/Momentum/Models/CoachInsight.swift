import Foundation

// MARK: - Coach Insight

struct CoachInsight: Identifiable, Codable {
    let id: UUID
    var type: InsightType
    var title: String
    var body: String
    var actionLabel: String?
    var actionPayload: [String: String]
    var createdAt: Date
    var isDismissed: Bool

    init(
        id: UUID = UUID(),
        type: InsightType,
        title: String,
        body: String,
        actionLabel: String? = nil,
        actionPayload: [String: String] = [:],
        createdAt: Date = Date(),
        isDismissed: Bool = false
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.body = body
        self.actionLabel = actionLabel
        self.actionPayload = actionPayload
        self.createdAt = createdAt
        self.isDismissed = isDismissed
    }
}

// MARK: - InsightType

enum InsightType: String, Codable {
    case upcomingMeeting     = "upcoming_meeting"
    case taskDeadline        = "task_deadline"
    case scheduleConflict    = "schedule_conflict"
    case preparationReminder = "preparation_reminder"
    case focusBlock          = "focus_block"
    case overdue             = "overdue"
    case dailyBriefing       = "daily_briefing"
    case weeklyReview        = "weekly_review"

    var icon: String {
        switch self {
        case .upcomingMeeting:     return "video.fill"
        case .taskDeadline:        return "exclamationmark.circle.fill"
        case .scheduleConflict:    return "xmark.circle.fill"
        case .preparationReminder: return "note.text"
        case .focusBlock:          return "brain.head.profile"
        case .overdue:             return "clock.badge.exclamationmark.fill"
        case .dailyBriefing:       return "sun.max.fill"
        case .weeklyReview:        return "chart.bar.fill"
        }
    }

    var color: String {
        switch self {
        case .upcomingMeeting:     return "blue"
        case .taskDeadline:        return "orange"
        case .scheduleConflict:    return "red"
        case .preparationReminder: return "purple"
        case .focusBlock:          return "green"
        case .overdue:             return "red"
        case .dailyBriefing:       return "yellow"
        case .weeklyReview:        return "indigo"
        }
    }
}

// MARK: - WorkingHours

struct WorkingHours: Codable {
    var startHour: Int    // e.g. 9 for 9am
    var endHour: Int      // e.g. 18 for 6pm
    var workDays: [Int]   // 1=Sunday, 2=Monday ... 7=Saturday

    static var `default`: WorkingHours {
        WorkingHours(startHour: 9, endHour: 18, workDays: [2, 3, 4, 5, 6])
    }

    func isWorkingTime(_ date: Date) -> Bool {
        let cal = Calendar.current
        let weekday = cal.component(.weekday, from: date)
        let hour = cal.component(.hour, from: date)
        return workDays.contains(weekday) && hour >= startHour && hour < endHour
    }
}
