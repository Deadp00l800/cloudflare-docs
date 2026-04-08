import Foundation

// MARK: - SyncService
// Orchestrates syncing from all sources: iCalendar, Google Calendar, Gmail

@MainActor
final class SyncService: ObservableObject {
    static let shared = SyncService()

    @Published var isSyncing: Bool = false
    @Published var lastSyncDate: Date?
    @Published var syncError: Error?

    private let calendarService = CalendarService.shared
    private let googleCalendarService = GoogleCalendarService.shared
    private let gmailService = GmailService.shared
    private let store = PersistenceStore.shared
    private let notificationService = NotificationService.shared
    private let auth = GoogleAuthService.shared

    private init() {}

    // MARK: - Full Sync

    func syncAll() async {
        guard !isSyncing else { return }
        isSyncing = true
        syncError = nil

        do {
            // 1. iCalendar (native)
            await synciCalendar()

            // 2. Google Calendar + Gmail (if signed in)
            if auth.isSignedIn {
                async let gcalSync: () = syncGoogleCalendar()
                async let gmailSync: () = syncGmail()
                await gcalSync
                await gmailSync
            }

            // 3. Reschedule all notifications
            for meeting in store.meetings where meeting.isUpcoming {
                await notificationService.scheduleMeetingReminders(meeting)
            }
            for task in store.tasks where !task.isCompleted {
                await notificationService.scheduleTaskReminders(task)
            }

            lastSyncDate = Date()
        }

        isSyncing = false
    }

    // MARK: - Individual Syncs

    private func synciCalendar() async {
        let now = Date()
        let futureWindow = now.addingTimeInterval(60 * 86400)  // 60 days ahead
        let pastWindow = now.addingTimeInterval(-7 * 86400)    // 7 days back

        let meetings = calendarService.fetchMeetings(from: pastWindow, to: futureWindow)
        store.mergeMeetings(fromCalendar: meetings)
    }

    private func syncGoogleCalendar() async {
        do {
            let meetings = try await googleCalendarService.fetchEvents(daysAhead: 60)
            store.mergeMeetings(fromCalendar: meetings)
        } catch {
            syncError = error
        }
    }

    private func syncGmail() async {
        do {
            let meetings = try await gmailService.fetchMeetingEmails(daysBack: 14)
            // Only add high-confidence emails as meetings
            let highConfidence = meetings.filter { _ in true }  // NLP confidence filtered inside
            store.mergeMeetings(fromCalendar: highConfidence)
        } catch {
            // Gmail sync is best-effort; don't surface error to user
        }
    }

    // MARK: - Background Refresh

    func performBackgroundSync() async {
        await syncAll()
        // Trigger coach analysis after sync
        await CoachService.shared.analyzeAndCoach()
    }
}
