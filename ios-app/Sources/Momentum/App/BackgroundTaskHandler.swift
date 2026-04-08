import BackgroundTasks
import UIKit

// MARK: - BackgroundTaskHandler
// Register and handle BGProcessingTask and BGAppRefreshTask for calendar sync + coach analysis

final class BackgroundTaskHandler {
    static let calendarSyncID = "com.momentum.calendar-sync"
    static let coachAnalysisID = "com.momentum.coach-analysis"

    static func registerAll() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: calendarSyncID, using: nil) { task in
            handleCalendarSync(task: task as! BGProcessingTask)
        }
        BGTaskScheduler.shared.register(forTaskWithIdentifier: coachAnalysisID, using: nil) { task in
            handleCoachAnalysis(task: task as! BGAppRefreshTask)
        }
    }

    static func scheduleCalendarSync() {
        let request = BGProcessingTaskRequest(identifier: calendarSyncID)
        request.requiresNetworkConnectivity = true
        request.requiresExternalPower = false
        // Run at most once per hour
        request.earliestBeginDate = Date(timeIntervalSinceNow: 3600)
        try? BGTaskScheduler.shared.submit(request)
    }

    static func scheduleCoachAnalysis() {
        let request = BGAppRefreshTaskRequest(identifier: coachAnalysisID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 1800)
        try? BGTaskScheduler.shared.submit(request)
    }

    private static func handleCalendarSync(task: BGProcessingTask) {
        scheduleCalendarSync()   // re-schedule for next run

        let operation = Task {
            await SyncService.shared.performBackgroundSync()
            task.setTaskCompleted(success: true)
        }

        task.expirationHandler = {
            operation.cancel()
            task.setTaskCompleted(success: false)
        }
    }

    private static func handleCoachAnalysis(task: BGAppRefreshTask) {
        scheduleCoachAnalysis()

        let operation = Task {
            await CoachService.shared.analyzeAndCoach()
            task.setTaskCompleted(success: true)
        }

        task.expirationHandler = {
            operation.cancel()
            task.setTaskCompleted(success: false)
        }
    }
}
