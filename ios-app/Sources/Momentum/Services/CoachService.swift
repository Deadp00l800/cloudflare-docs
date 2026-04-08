import Foundation
import Combine

// MARK: - CoachService
// The proactive AI coach that generates insights, schedules focus blocks,
// and keeps the user on top of everything

@MainActor
final class CoachService: ObservableObject {
    static let shared = CoachService()

    @Published var insights: [CoachInsight] = []
    @Published var workingHours: WorkingHours = {
        if let data = UserDefaults.standard.data(forKey: "workingHours"),
           let wh = try? JSONDecoder().decode(WorkingHours.self, from: data) {
            return wh
        }
        return .default
    }()

    private let calendarService = CalendarService.shared
    private let notificationService = NotificationService.shared
    private let store = PersistenceStore.shared
    private var analysisTimer: Timer?

    private init() {
        startPeriodicAnalysis()
    }

    // MARK: - Periodic Analysis (runs every 30 min)

    private func startPeriodicAnalysis() {
        analysisTimer = Timer.scheduledTimer(withTimeInterval: 1800, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.analyzeAndCoach()
            }
        }
        Task { await analyzeAndCoach() }
    }

    func analyzeAndCoach() async {
        var newInsights: [CoachInsight] = []

        let meetings = store.meetings
        let tasks = store.tasks

        newInsights += generateMeetingInsights(meetings: meetings)
        newInsights += generateTaskInsights(tasks: tasks)
        newInsights += detectConflicts(meetings: meetings)
        newInsights += generateFocusRecommendations(tasks: tasks, meetings: meetings)
        newInsights += generateDailyBriefing(meetings: meetings, tasks: tasks)

        // Merge: keep dismissed, add new
        let dismissedIDs = Set(insights.filter { $0.isDismissed }.map { $0.id })
        insights = insights.filter { $0.isDismissed } + newInsights.filter { !dismissedIDs.contains($0.id) }

        // Send push notifications for time-sensitive insights
        for insight in newInsights where !dismissedIDs.contains(insight.id) {
            if insight.type == .scheduleConflict || insight.type == .overdue {
                await notificationService.sendCoachNotification(
                    title: insight.title,
                    body: insight.body,
                    userInfo: ["insightID": insight.id.uuidString]
                )
            }
        }
    }

    // MARK: - Meeting Insights

    private func generateMeetingInsights(meetings: [Meeting]) -> [CoachInsight] {
        var results: [CoachInsight] = []
        let now = Date()

        for meeting in meetings where !meeting.isCompleted {
            let hoursAway = meeting.startDate.timeIntervalSinceNow / 3600

            // Upcoming in < 2 hours
            if hoursAway > 0 && hoursAway < 2 {
                results.append(CoachInsight(
                    type: .upcomingMeeting,
                    title: "\(meeting.title) starts soon",
                    body: "You have \"\(meeting.title)\" in \(formatDuration(meeting.startDate.timeIntervalSinceNow)). \(meeting.attendees.isEmpty ? "" : "With \(meeting.attendees.count) attendees.")",
                    actionLabel: meeting.videoLink != nil ? "Join Video Call" : "View Details",
                    actionPayload: ["meetingID": meeting.id.uuidString]
                ))
            }

            // Needs preparation (1 day away, no notes)
            if hoursAway > 0 && hoursAway < 24 && (meeting.notes == nil || meeting.notes!.isEmpty) {
                results.append(CoachInsight(
                    type: .preparationReminder,
                    title: "Prepare for \(meeting.title)",
                    body: "This meeting is \(formatDuration(meeting.startDate.timeIntervalSinceNow)) away. Consider adding notes or an agenda.",
                    actionLabel: "Add Notes",
                    actionPayload: ["meetingID": meeting.id.uuidString]
                ))
            }
        }
        return results
    }

    // MARK: - Task Insights

    private func generateTaskInsights(tasks: [MomentumTask]) -> [CoachInsight] {
        var results: [CoachInsight] = []

        for task in tasks where !task.isCompleted {
            if task.isOverdue {
                results.append(CoachInsight(
                    type: .overdue,
                    title: "Overdue: \(task.title)",
                    body: "This task missed its deadline. Schedule time now to finish it.",
                    actionLabel: "Schedule Time",
                    actionPayload: ["taskID": task.id.uuidString]
                ))
            } else if let deadline = task.deadline {
                let hoursLeft = deadline.timeIntervalSinceNow / 3600
                if hoursLeft < 24 && task.completionPercentage < 0.8 {
                    results.append(CoachInsight(
                        type: .taskDeadline,
                        title: "\(task.title) due in \(Int(hoursLeft))h",
                        body: "Only \(Int(task.completionPercentage * 100))% scheduled. You need \(formatDuration(task.remainingTime)) more of work time.",
                        actionLabel: "Schedule Focus Block",
                        actionPayload: ["taskID": task.id.uuidString]
                    ))
                }
            }
        }
        return results
    }

    // MARK: - Conflict Detection

    private func detectConflicts(meetings: [Meeting]) -> [CoachInsight] {
        var results: [CoachInsight] = []
        let upcoming = meetings.filter { $0.isUpcoming }.sorted { $0.startDate < $1.startDate }

        for i in 0..<upcoming.count {
            for j in (i+1)..<upcoming.count {
                let a = upcoming[i], b = upcoming[j]
                if a.endDate > b.startDate {
                    results.append(CoachInsight(
                        type: .scheduleConflict,
                        title: "Schedule Conflict",
                        body: "\"\(a.title)\" and \"\(b.title)\" overlap. Review and resolve the conflict.",
                        actionLabel: "View Conflict",
                        actionPayload: ["meetingA": a.id.uuidString, "meetingB": b.id.uuidString]
                    ))
                }
            }
        }
        return results
    }

    // MARK: - Focus Block Recommendations

    private func generateFocusRecommendations(tasks: [MomentumTask], meetings: [Meeting]) -> [CoachInsight] {
        var results: [CoachInsight] = []

        let unscheduledTasks = tasks.filter {
            !$0.isCompleted && $0.remainingTime > 0
        }.sorted { $0.urgencyScore > $1.urgencyScore }

        guard let topTask = unscheduledTasks.first else { return results }

        let freeSlots = calendarService.freeSlotsInRange(
            start: Date(),
            end: Date().addingTimeInterval(7 * 86400),
            slotDuration: min(topTask.remainingTime, 7200),  // max 2h blocks
            workingHours: workingHours
        )

        if let nextSlot = freeSlots.first {
            let formatter = DateFormatter()
            formatter.dateStyle = .short
            formatter.timeStyle = .short
            results.append(CoachInsight(
                type: .focusBlock,
                title: "Schedule: \(topTask.title)",
                body: "You have a free slot \(formatter.string(from: nextSlot.startDate)). Block it for focused work on \"\(topTask.title)\".",
                actionLabel: "Block This Time",
                actionPayload: [
                    "taskID": topTask.id.uuidString,
                    "slotStart": String(nextSlot.startDate.timeIntervalSince1970),
                    "slotEnd": String(nextSlot.endDate.timeIntervalSince1970)
                ]
            ))
        }

        return results
    }

    // MARK: - Daily Briefing

    private func generateDailyBriefing(meetings: [Meeting], tasks: [MomentumTask]) -> [CoachInsight] {
        let cal = Calendar.current
        guard cal.isDateInToday(Date()) else { return [] }

        let todayMeetings = meetings.filter { cal.isDateInToday($0.startDate) && !$0.isCompleted }
        let dueSoon = tasks.filter {
            !$0.isCompleted &&
            $0.deadline.map { cal.isDateInToday($0) || $0.timeIntervalSinceNow < 86400 } == true
        }

        var bodyParts: [String] = []
        if !todayMeetings.isEmpty { bodyParts.append("\(todayMeetings.count) meeting(s) today") }
        if !dueSoon.isEmpty { bodyParts.append("\(dueSoon.count) task(s) due soon") }
        if bodyParts.isEmpty { return [] }

        return [CoachInsight(
            type: .dailyBriefing,
            title: "Good morning! Here's your day",
            body: bodyParts.joined(separator: " · "),
            actionLabel: "Open Dashboard",
            actionPayload: [:]
        )]
    }

    // MARK: - Smart Task Scheduling

    /// Automatically find and block the best available time slots for a task
    func autoScheduleTask(_ task: MomentumTask) async -> [TimeBlock] {
        let remaining = task.remainingTime
        guard remaining > 0 else { return [] }

        let endBound = task.deadline ?? Date().addingTimeInterval(7 * 86400)
        let blockSize: TimeInterval = min(remaining, 7200)  // max 2h chunks

        let freeSlots = calendarService.freeSlotsInRange(
            start: Date().addingTimeInterval(900),  // start 15 min from now
            end: endBound,
            slotDuration: blockSize,
            workingHours: workingHours
        )

        var blocked: [TimeBlock] = []
        var totalBlocked: TimeInterval = 0

        for slot in freeSlots {
            guard totalBlocked < remaining else { break }
            do {
                let eventID = try calendarService.saveTaskBlock(slot, taskTitle: task.title)
                let block = TimeBlock(startDate: slot.startDate, endDate: slot.endDate, calendarEventID: eventID)
                blocked.append(block)
                totalBlocked += slot.duration
            } catch { continue }
        }

        return blocked
    }

    func dismissInsight(_ insight: CoachInsight) {
        if let idx = insights.firstIndex(where: { $0.id == insight.id }) {
            insights[idx].isDismissed = true
        }
    }

    // MARK: - Working Hours

    func saveWorkingHours(_ wh: WorkingHours) {
        workingHours = wh
        if let data = try? JSONEncoder().encode(wh) {
            UserDefaults.standard.set(data, forKey: "workingHours")
        }
    }

    // MARK: - Helpers

    private func formatDuration(_ interval: TimeInterval) -> String {
        let abs = Swift.abs(interval)
        if abs < 60 { return "less than a minute" }
        if abs < 3600 { return "\(Int(abs / 60)) minutes" }
        if abs < 86400 { return "\(Int(abs / 3600)) hour(s)" }
        return "\(Int(abs / 86400)) day(s)"
    }
}
