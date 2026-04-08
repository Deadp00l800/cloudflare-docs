import SwiftUI

// MARK: - MainTabView

struct MainTabView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var dashboardVM = DashboardViewModel()
    @StateObject private var meetingsVM = MeetingsViewModel()
    @StateObject private var tasksVM = TasksViewModel()
    @StateObject private var coachService = CoachService.shared

    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            DashboardView(viewModel: dashboardVM)
                .tabItem {
                    Label("Today", systemImage: "sun.max.fill")
                }
                .tag(0)

            MeetingsView(viewModel: meetingsVM)
                .tabItem {
                    Label("Meetings", systemImage: "video.fill")
                }
                .badge(badgeCount(for: .meetings))
                .tag(1)

            TasksView(viewModel: tasksVM)
                .tabItem {
                    Label("Tasks", systemImage: "checkmark.circle.fill")
                }
                .badge(tasksVM.totalOverdue > 0 ? "\(tasksVM.totalOverdue)" : nil)
                .tag(2)

            CoachView()
                .tabItem {
                    Label("Coach", systemImage: "brain.head.profile")
                }
                .badge(coachBadge)
                .tag(3)

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
                .tag(4)
        }
        .task {
            await appState.requestPermissions()
            NotificationService.shared.registerCategories()
            await NotificationService.shared.scheduleDailyBriefing()
            await SyncService.shared.syncAll()
        }
        .onReceive(NotificationCenter.default.publisher(for: .notificationTapped)) { notification in
            handleNotificationTap(notification.userInfo)
        }
    }

    private func badgeCount(for tab: Tab) -> String? {
        let count: Int
        switch tab {
        case .meetings:
            count = dashboardVM.todayMeetings.count
        }
        return count > 0 ? "\(count)" : nil
    }

    private var coachBadge: String? {
        let count = coachService.insights.filter { !$0.isDismissed }.count
        return count > 0 ? "\(count)" : nil
    }

    private func handleNotificationTap(_ userInfo: [AnyHashable: Any]?) {
        guard let type = userInfo?["type"] as? String else { return }
        switch type {
        case "meeting":   selectedTab = 1
        case "task":      selectedTab = 2
        case "coach":     selectedTab = 3
        default:          selectedTab = 0
        }
    }

    enum Tab { case meetings }
}
