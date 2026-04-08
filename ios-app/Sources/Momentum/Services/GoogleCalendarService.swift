import Foundation

// MARK: - GoogleCalendarService
// Syncs meetings with Google Calendar via REST API

final class GoogleCalendarService {
    static let shared = GoogleCalendarService()

    private let baseURL = "https://www.googleapis.com/calendar/v3"
    private let auth = GoogleAuthService.shared
    private let dateFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private init() {}

    // MARK: - Fetch Events

    func fetchEvents(calendarID: String = "primary", daysAhead: Int = 30) async throws -> [Meeting] {
        let token = try await auth.accessToken()
        let now = Date()
        let future = now.addingTimeInterval(Double(daysAhead) * 86400)

        var components = URLComponents(string: "\(baseURL)/calendars/\(calendarID)/events")!
        components.queryItems = [
            URLQueryItem(name: "timeMin", value: dateFormatter.string(from: now)),
            URLQueryItem(name: "timeMax", value: dateFormatter.string(from: future)),
            URLQueryItem(name: "singleEvents", value: "true"),
            URLQueryItem(name: "orderBy", value: "startTime"),
            URLQueryItem(name: "maxResults", value: "100")
        ]

        var request = URLRequest(url: components.url!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, _) = try await URLSession.shared.data(for: request)
        let response = try JSONDecoder().decode(GCalEventList.self, from: data)

        return response.items?.compactMap { convertEvent($0) } ?? []
    }

    // MARK: - Create / Update Event

    @discardableResult
    func createEvent(_ meeting: Meeting, calendarID: String = "primary") async throws -> String {
        let token = try await auth.accessToken()
        let url = URL(string: "\(baseURL)/calendars/\(calendarID)/events")!

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = buildEventBody(from: meeting)
        request.httpBody = try JSONEncoder().encode(body)

        let (data, _) = try await URLSession.shared.data(for: request)
        let created = try JSONDecoder().decode(GCalEvent.self, from: data)
        return created.id
    }

    @discardableResult
    func updateEvent(_ meeting: Meeting, calendarID: String = "primary") async throws -> String {
        guard let eventID = meeting.googleEventID else {
            return try await createEvent(meeting, calendarID: calendarID)
        }
        let token = try await auth.accessToken()
        let url = URL(string: "\(baseURL)/calendars/\(calendarID)/events/\(eventID)")!

        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = buildEventBody(from: meeting)
        request.httpBody = try JSONEncoder().encode(body)

        let (data, _) = try await URLSession.shared.data(for: request)
        let updated = try JSONDecoder().decode(GCalEvent.self, from: data)
        return updated.id
    }

    func deleteEvent(_ eventID: String, calendarID: String = "primary") async throws {
        let token = try await auth.accessToken()
        let url = URL(string: "\(baseURL)/calendars/\(calendarID)/events/\(eventID)")!

        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        _ = try await URLSession.shared.data(for: request)
    }

    // MARK: - Free/Busy Query

    func queryFreeBusy(start: Date, end: Date, calendarID: String = "primary") async throws -> [DateInterval] {
        let token = try await auth.accessToken()
        let url = URL(string: "\(baseURL)/freeBusy")!

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "timeMin": dateFormatter.string(from: start),
            "timeMax": dateFormatter.string(from: end),
            "items": [["id": calendarID]]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await URLSession.shared.data(for: request)
        let response = try JSONDecoder().decode(GCalFreeBusyResponse.self, from: data)
        let busyPeriods = response.calendars[calendarID]?.busy ?? []

        return busyPeriods.compactMap { period in
            guard let s = dateFormatter.date(from: period.start),
                  let e = dateFormatter.date(from: period.end) else { return nil }
            return DateInterval(start: s, end: e)
        }
    }

    // MARK: - Helpers

    private func convertEvent(_ event: GCalEvent) -> Meeting? {
        guard let startStr = event.start?.dateTime ?? event.start?.date,
              let endStr = event.end?.dateTime ?? event.end?.date,
              let start = dateFormatter.date(from: startStr) ?? parseDate(startStr),
              let end = dateFormatter.date(from: endStr) ?? parseDate(endStr) else {
            return nil
        }

        return Meeting(
            title: event.summary ?? "Untitled",
            startDate: start,
            endDate: end,
            location: event.location,
            videoLink: event.conferenceData?.entryPoints?.first(where: { $0.entryPointType == "video" })?.uri,
            notes: event.description,
            attendees: event.attendees?.map {
                Attendee(
                    name: $0.displayName ?? $0.email,
                    email: $0.email,
                    isOrganizer: $0.organizer ?? false
                )
            } ?? [],
            source: .googleCalendar,
            reminders: ReminderBenchmark.defaults,
            googleEventID: event.id
        )
    }

    private func buildEventBody(from meeting: Meeting) -> GCalEventBody {
        GCalEventBody(
            summary: meeting.title,
            description: meeting.notes,
            location: meeting.location,
            start: GCalEventTime(dateTime: dateFormatter.string(from: meeting.startDate), timeZone: TimeZone.current.identifier),
            end: GCalEventTime(dateTime: dateFormatter.string(from: meeting.endDate), timeZone: TimeZone.current.identifier),
            attendees: meeting.attendees.map { GCalAttendeeBody(email: $0.email, displayName: $0.name) },
            reminders: GCalReminders(useDefault: false, overrides: meeting.reminders.filter { $0.isEnabled }.map {
                GCalReminder(method: "popup", minutes: Int(abs($0.offset) / 60))
            })
        )
    }

    private func parseDate(_ string: String) -> Date? {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: string)
    }
}

// MARK: - Google Calendar API Models

private struct GCalEventList: Decodable {
    let items: [GCalEvent]?
}

private struct GCalEvent: Decodable {
    let id: String
    let summary: String?
    let description: String?
    let location: String?
    let start: GCalEventTime?
    let end: GCalEventTime?
    let attendees: [GCalAttendee]?
    let conferenceData: GCalConferenceData?
}

private struct GCalEventTime: Codable {
    let dateTime: String?
    let date: String?
    let timeZone: String?
}

private struct GCalAttendee: Decodable {
    let email: String
    let displayName: String?
    let organizer: Bool?
}

private struct GCalConferenceData: Decodable {
    let entryPoints: [GCalEntryPoint]?
}

private struct GCalEntryPoint: Decodable {
    let entryPointType: String
    let uri: String
}

private struct GCalEventBody: Encodable {
    let summary: String
    let description: String?
    let location: String?
    let start: GCalEventTime
    let end: GCalEventTime
    let attendees: [GCalAttendeeBody]
    let reminders: GCalReminders
}

private struct GCalAttendeeBody: Encodable {
    let email: String
    let displayName: String
}

private struct GCalReminders: Encodable {
    let useDefault: Bool
    let overrides: [GCalReminder]
}

private struct GCalReminder: Encodable {
    let method: String
    let minutes: Int
}

private struct GCalFreeBusyResponse: Decodable {
    let calendars: [String: GCalBusyCalendar]
}

private struct GCalBusyCalendar: Decodable {
    let busy: [GCalBusyPeriod]
}

private struct GCalBusyPeriod: Decodable {
    let start: String
    let end: String
}
