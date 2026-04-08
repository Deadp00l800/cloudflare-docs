import Foundation
import Combine

// MARK: - MeetingsViewModel

@MainActor
final class MeetingsViewModel: ObservableObject {
    @Published var meetings: [Meeting] = []
    @Published var filter: MeetingFilter = .upcoming
    @Published var searchText: String = ""
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?

    private let store = PersistenceStore.shared
    private let calendarService = CalendarService.shared
    private let googleCalendarService = GoogleCalendarService.shared
    private let notificationService = NotificationService.shared
    private var cancellables = Set<AnyCancellable>()

    init() {
        store.$meetings
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.applyFilter() }
            .store(in: &cancellables)

        $filter
            .sink { [weak self] _ in self?.applyFilter() }
            .store(in: &cancellables)

        $searchText
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.applyFilter() }
            .store(in: &cancellables)

        applyFilter()
    }

    // MARK: - Filter

    enum MeetingFilter: String, CaseIterable {
        case today = "Today"
        case upcoming = "Upcoming"
        case all = "All"
    }

    private func applyFilter() {
        var filtered = store.meetings

        switch filter {
        case .today:
            filtered = filtered.filter { Calendar.current.isDateInToday($0.startDate) }
        case .upcoming:
            filtered = filtered.filter { $0.isUpcoming }
        case .all:
            break
        }

        if !searchText.isEmpty {
            let q = searchText.lowercased()
            filtered = filtered.filter {
                $0.title.lowercased().contains(q) ||
                $0.attendees.contains { $0.name.lowercased().contains(q) } ||
                ($0.location?.lowercased().contains(q) == true)
            }
        }

        meetings = filtered.sorted { $0.startDate < $1.startDate }
    }

    // MARK: - CRUD

    func saveMeeting(_ meeting: inout Meeting) async {
        isLoading = true
        defer { isLoading = false }

        do {
            // Save to native calendar
            let calID = try calendarService.saveMeeting(meeting)
            meeting.calendarEventID = calID

            // Schedule notifications
            await notificationService.scheduleMeetingReminders(meeting)

            // Persist locally
            store.upsertMeeting(meeting)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteMeeting(_ meeting: Meeting) async {
        // Remove from native calendar
        if let calID = meeting.calendarEventID {
            try? calendarService.deleteEvent(identifier: calID)
        }
        // Remove from Google Calendar
        if let googleID = meeting.googleEventID {
            try? await googleCalendarService.deleteEvent(googleID)
        }
        // Cancel notifications
        await notificationService.cancelNotifications(for: "meeting-\(meeting.id.uuidString)")
        // Remove from store
        store.deleteMeeting(id: meeting.id)
    }

    func toggleComplete(_ meeting: Meeting) {
        var updated = meeting
        updated.isCompleted.toggle()
        store.upsertMeeting(updated)
    }

    // MARK: - Grouping

    var groupedMeetings: [(key: String, meetings: [Meeting])] {
        let grouped = Dictionary(grouping: meetings) { meeting -> String in
            if Calendar.current.isDateInToday(meeting.startDate) { return "Today" }
            if Calendar.current.isDateInTomorrow(meeting.startDate) { return "Tomorrow" }
            let formatter = DateFormatter()
            formatter.dateFormat = "EEEE, MMM d"
            return formatter.string(from: meeting.startDate)
        }

        return grouped
            .sorted { a, b in
                let order = ["Today", "Tomorrow"]
                let ai = order.firstIndex(of: a.key) ?? 999
                let bi = order.firstIndex(of: b.key) ?? 999
                if ai != bi { return ai < bi }
                return (a.value.first?.startDate ?? Date()) < (b.value.first?.startDate ?? Date())
            }
            .map { (key: $0.key, meetings: $0.value.sorted { $0.startDate < $1.startDate }) }
    }
}
