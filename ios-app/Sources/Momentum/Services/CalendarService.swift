import Foundation
import EventKit

// MARK: - CalendarService
// Reads and writes events to the native iOS/macOS calendar (EventKit)

@MainActor
final class CalendarService: ObservableObject {
    static let shared = CalendarService()

    private let store = EKEventStore()
    @Published var authorizationStatus: EKAuthorizationStatus = .notDetermined

    private init() {
        authorizationStatus = EKEventStore.authorizationStatus(for: .event)
    }

    // MARK: - Authorization

    func requestAccess() async -> Bool {
        do {
            let granted = try await store.requestFullAccessToEvents()
            authorizationStatus = EKEventStore.authorizationStatus(for: .event)
            return granted
        } catch {
            return false
        }
    }

    // MARK: - Fetch Events

    /// Fetch all calendar events in a date range and convert to Meeting objects
    func fetchMeetings(from start: Date, to end: Date) -> [Meeting] {
        guard authorizationStatus == .fullAccess else { return [] }

        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        let ekEvents = store.events(matching: predicate)

        return ekEvents.compactMap { ekEvent in
            guard !ekEvent.isAllDay else { return nil }
            return Meeting(
                title: ekEvent.title ?? "Untitled",
                startDate: ekEvent.startDate,
                endDate: ekEvent.endDate,
                location: ekEvent.location,
                notes: ekEvent.notes,
                attendees: ekEvent.attendees?.map { participant in
                    Attendee(
                        name: participant.name ?? participant.url.absoluteString,
                        email: participant.url.absoluteString.replacingOccurrences(of: "mailto:", with: ""),
                        isOrganizer: participant.participantRole == .chair
                    )
                } ?? [],
                source: .iCalendar,
                reminders: ReminderBenchmark.defaults,
                calendarEventID: ekEvent.eventIdentifier
            )
        }
    }

    // MARK: - Create / Update Events

    /// Write a Meeting back to the native calendar
    @discardableResult
    func saveMeeting(_ meeting: Meeting, calendarName: String? = nil) throws -> String {
        let event: EKEvent
        if let existingID = meeting.calendarEventID,
           let existing = store.event(withIdentifier: existingID) {
            event = existing
        } else {
            event = EKEvent(eventStore: store)
        }

        event.title = meeting.title
        event.startDate = meeting.startDate
        event.endDate = meeting.endDate
        event.location = meeting.location
        event.notes = meeting.notes
        event.url = meeting.videoLink.flatMap { URL(string: $0) }

        // Pick target calendar
        if let name = calendarName,
           let cal = store.calendars(for: .event).first(where: { $0.title == name }) {
            event.calendar = cal
        } else {
            event.calendar = store.defaultCalendarForNewEvents
        }

        // Set alarms from reminder benchmarks
        event.alarms = meeting.reminders
            .filter { $0.isEnabled }
            .map { EKAlarm(relativeOffset: $0.offset) }

        try store.save(event, span: .thisEvent)
        return event.eventIdentifier
    }

    /// Schedule a focus/work block for a task
    @discardableResult
    func saveTaskBlock(_ block: TimeBlock, taskTitle: String) throws -> String {
        let event = EKEvent(eventStore: store)
        event.title = "Focus: \(taskTitle)"
        event.startDate = block.startDate
        event.endDate = block.endDate
        event.calendar = store.defaultCalendarForNewEvents
        event.notes = "Scheduled work block created by Momentum"
        event.alarms = [EKAlarm(relativeOffset: -300)]  // 5 min reminder
        try store.save(event, span: .thisEvent)
        return event.eventIdentifier
    }

    func deleteEvent(identifier: String) throws {
        guard let event = store.event(withIdentifier: identifier) else { return }
        try store.remove(event, span: .thisEvent)
    }

    // MARK: - Free/Busy

    /// Return time slots that are free between start and end date
    func freeSlotsInRange(start: Date, end: Date, slotDuration: TimeInterval, workingHours: WorkingHours) -> [TimeBlock] {
        let busyEvents = fetchMeetings(from: start, to: end)
        var freeSlots: [TimeBlock] = []

        var cursor = start
        let calendar = Calendar.current

        while cursor.addingTimeInterval(slotDuration) <= end {
            // Respect working hours
            guard workingHours.isWorkingTime(cursor) else {
                cursor = cursor.addingTimeInterval(slotDuration)
                continue
            }

            let slotEnd = cursor.addingTimeInterval(slotDuration)
            let conflicts = busyEvents.filter { meeting in
                meeting.startDate < slotEnd && meeting.endDate > cursor
            }

            if conflicts.isEmpty {
                freeSlots.append(TimeBlock(startDate: cursor, endDate: slotEnd))
            }

            cursor = cursor.addingTimeInterval(slotDuration)
        }

        return freeSlots
    }
}
