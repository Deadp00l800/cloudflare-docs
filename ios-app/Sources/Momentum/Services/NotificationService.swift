import Foundation
import UserNotifications

// MARK: - NotificationService
// Manages all local push notifications for meetings, tasks, and coach insights

final class NotificationService {
    static let shared = NotificationService()

    private let center = UNUserNotificationCenter.current()

    private init() {}

    // MARK: - Authorization

    func requestAuthorization() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge, .timeSensitive])
        } catch {
            return false
        }
    }

    var isAuthorized: Bool {
        get async {
            let settings = await center.notificationSettings()
            return settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
        }
    }

    // MARK: - Meeting Notifications

    /// Schedule all reminder notifications for a meeting
    func scheduleMeetingReminders(_ meeting: Meeting) async {
        // Remove existing notifications for this meeting
        await cancelNotifications(for: "meeting-\(meeting.id.uuidString)")

        for reminder in meeting.reminders where reminder.isEnabled {
            let triggerDate = meeting.startDate.addingTimeInterval(reminder.offset)
            guard triggerDate > Date() else { continue }

            let content = UNMutableNotificationContent()
            content.title = meeting.title
            content.body = buildMeetingBody(meeting: meeting, offset: reminder.offset)
            content.sound = .defaultCritical
            content.interruptionLevel = abs(reminder.offset) <= 900 ? .timeSensitive : .active
            content.userInfo = [
                "type": "meeting",
                "id": meeting.id.uuidString
            ]

            // Add action buttons
            content.categoryIdentifier = "MEETING_REMINDER"

            let comps = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute, .second],
                from: triggerDate
            )
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let identifier = "meeting-\(meeting.id.uuidString)-\(reminder.id.uuidString)"

            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    // MARK: - Task Notifications

    func scheduleTaskReminders(_ task: MomentumTask) async {
        await cancelNotifications(for: "task-\(task.id.uuidString)")
        guard let deadline = task.deadline else { return }

        for reminder in task.reminders where reminder.isEnabled {
            let triggerDate = deadline.addingTimeInterval(reminder.offset)
            guard triggerDate > Date() else { continue }

            let content = UNMutableNotificationContent()
            content.title = "Task Due: \(task.title)"
            content.body = buildTaskBody(task: task, triggerDate: triggerDate, deadline: deadline)
            content.sound = .default
            content.interruptionLevel = task.priority >= .high ? .timeSensitive : .active
            content.userInfo = [
                "type": "task",
                "id": task.id.uuidString
            ]
            content.categoryIdentifier = "TASK_REMINDER"

            let comps = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute],
                from: triggerDate
            )
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let identifier = "task-\(task.id.uuidString)-\(reminder.id.uuidString)"

            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    // MARK: - Coach Insight Notifications

    func sendCoachNotification(title: String, body: String, delay: TimeInterval = 0, userInfo: [String: String] = [:]) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.categoryIdentifier = "COACH_INSIGHT"
        var info: [AnyHashable: Any] = ["type": "coach"]
        userInfo.forEach { info[$0.key] = $0.value }
        content.userInfo = info

        let trigger = delay > 0
            ? UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
            : nil
        let identifier = "coach-\(UUID().uuidString)"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try? await center.add(request)
    }

    // MARK: - Daily Briefing

    func scheduleDailyBriefing(hour: Int = 8, minute: Int = 0) async {
        await center.removePendingNotificationRequests(withIdentifiers: ["daily-briefing"])

        let content = UNMutableNotificationContent()
        content.title = "Good morning! Your day is ready."
        content.body = "Tap to see today's meetings and tasks."
        content.sound = .default
        content.categoryIdentifier = "DAILY_BRIEFING"
        content.userInfo = ["type": "daily_briefing"]

        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)

        let request = UNNotificationRequest(identifier: "daily-briefing", content: content, trigger: trigger)
        try? await center.add(request)
    }

    // MARK: - Cancel

    func cancelNotifications(for prefix: String) async {
        let pending = await center.pendingNotificationRequests()
        let toRemove = pending.filter { $0.identifier.hasPrefix(prefix) }.map { $0.identifier }
        center.removePendingNotificationRequests(withIdentifiers: toRemove)
    }

    func cancelAll() {
        center.removeAllPendingNotificationRequests()
    }

    // MARK: - Register Categories

    func registerCategories() {
        let joinAction = UNNotificationAction(
            identifier: "JOIN_MEETING",
            title: "Join Now",
            options: .foreground
        )
        let snoozeAction = UNNotificationAction(
            identifier: "SNOOZE",
            title: "Snooze 5 min",
            options: []
        )
        let doneAction = UNNotificationAction(
            identifier: "MARK_DONE",
            title: "Mark Done",
            options: .destructive
        )
        let scheduleAction = UNNotificationAction(
            identifier: "SCHEDULE_BLOCK",
            title: "Schedule Focus Block",
            options: .foreground
        )

        let meetingCategory = UNNotificationCategory(
            identifier: "MEETING_REMINDER",
            actions: [joinAction, snoozeAction],
            intentIdentifiers: [],
            options: []
        )
        let taskCategory = UNNotificationCategory(
            identifier: "TASK_REMINDER",
            actions: [scheduleAction, doneAction],
            intentIdentifiers: [],
            options: []
        )
        let coachCategory = UNNotificationCategory(
            identifier: "COACH_INSIGHT",
            actions: [],
            intentIdentifiers: [],
            options: []
        )
        let briefingCategory = UNNotificationCategory(
            identifier: "DAILY_BRIEFING",
            actions: [],
            intentIdentifiers: [],
            options: []
        )

        center.setNotificationCategories([meetingCategory, taskCategory, coachCategory, briefingCategory])
    }

    // MARK: - Body Builders

    private func buildMeetingBody(meeting: Meeting, offset: TimeInterval) -> String {
        let abs = abs(offset)
        var timeLabel = ""
        if abs < 60 { timeLabel = "now" }
        else if abs < 3600 { timeLabel = "in \(Int(abs / 60)) minutes" }
        else if abs < 86400 { timeLabel = "in \(Int(abs / 3600)) hour(s)" }
        else { timeLabel = "tomorrow" }

        var parts: [String] = ["Starting \(timeLabel)."]
        if let location = meeting.location { parts.append("📍 \(location)") }
        if let link = meeting.videoLink { parts.append("🔗 Video link available") }
        if !meeting.attendees.isEmpty { parts.append("👥 \(meeting.attendees.count) attendees") }
        return parts.joined(separator: " ")
    }

    private func buildTaskBody(task: MomentumTask, triggerDate: Date, deadline: Date) -> String {
        let hoursLeft = deadline.timeIntervalSince(triggerDate) / 3600
        var label = ""
        if hoursLeft < 1 { label = "less than an hour" }
        else if hoursLeft < 24 { label = "\(Int(hoursLeft)) hour(s)" }
        else { label = "\(Int(hoursLeft / 24)) day(s)" }
        return "Deadline in \(label). \(Int(task.completionPercentage * 100))% complete."
    }
}
