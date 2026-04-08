import Foundation
import EventKit

// MARK: - Meeting Model

struct Meeting: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var startDate: Date
    var endDate: Date
    var location: String?
    var videoLink: String?
    var notes: String?
    var attendees: [Attendee]
    var source: EventSource
    var reminders: [ReminderBenchmark]
    var calendarEventID: String?     // EventKit event ID
    var googleEventID: String?       // Google Calendar event ID
    var isCompleted: Bool
    var priority: Priority

    init(
        id: UUID = UUID(),
        title: String,
        startDate: Date,
        endDate: Date,
        location: String? = nil,
        videoLink: String? = nil,
        notes: String? = nil,
        attendees: [Attendee] = [],
        source: EventSource = .manual,
        reminders: [ReminderBenchmark] = ReminderBenchmark.defaults,
        calendarEventID: String? = nil,
        googleEventID: String? = nil,
        isCompleted: Bool = false,
        priority: Priority = .medium
    ) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.location = location
        self.videoLink = videoLink
        self.notes = notes
        self.attendees = attendees
        self.source = source
        self.reminders = reminders
        self.calendarEventID = calendarEventID
        self.googleEventID = googleEventID
        self.isCompleted = isCompleted
        self.priority = priority
    }

    var duration: TimeInterval { endDate.timeIntervalSince(startDate) }
    var isUpcoming: Bool { startDate > Date() }
    var isToday: Bool { Calendar.current.isDateInToday(startDate) }
    var isThisWeek: Bool { Calendar.current.isDate(startDate, equalTo: Date(), toGranularity: .weekOfYear) }

    var timeUntilStart: TimeInterval { startDate.timeIntervalSinceNow }

    var statusLabel: String {
        if isCompleted { return "Completed" }
        if timeUntilStart < 0 { return "In Progress" }
        if timeUntilStart < 900 { return "Starting Soon" }  // 15 min
        return "Upcoming"
    }
}

// MARK: - Attendee

struct Attendee: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var email: String
    var isOrganizer: Bool

    init(id: UUID = UUID(), name: String, email: String, isOrganizer: Bool = false) {
        self.id = id
        self.name = name
        self.email = email
        self.isOrganizer = isOrganizer
    }
}

// MARK: - EventSource

enum EventSource: String, Codable, CaseIterable {
    case manual = "Manual"
    case iCalendar = "iCalendar"
    case googleCalendar = "Google Calendar"
    case gmail = "Gmail"
    case sms = "Messages"

    var icon: String {
        switch self {
        case .manual: return "pencil.circle.fill"
        case .iCalendar: return "calendar"
        case .googleCalendar: return "g.circle.fill"
        case .gmail: return "envelope.fill"
        case .sms: return "message.fill"
        }
    }
}

// MARK: - Priority

enum Priority: String, Codable, CaseIterable, Comparable {
    case low = "Low"
    case medium = "Medium"
    case high = "High"
    case critical = "Critical"

    static func < (lhs: Priority, rhs: Priority) -> Bool {
        let order: [Priority] = [.low, .medium, .high, .critical]
        return order.firstIndex(of: lhs)! < order.firstIndex(of: rhs)!
    }

    var color: String {
        switch self {
        case .low: return "blue"
        case .medium: return "yellow"
        case .high: return "orange"
        case .critical: return "red"
        }
    }
}
