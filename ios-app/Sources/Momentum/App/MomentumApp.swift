import SwiftUI
import UserNotifications
import GoogleSignIn

@main
struct MomentumApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            if appState.isOnboarded {
                MainTabView()
                    .environmentObject(appState)
            } else {
                OnboardingView()
                    .environmentObject(appState)
            }
        }
    }
}

// MARK: - AppState

@MainActor
final class AppState: ObservableObject {
    @Published var isOnboarded: Bool
    @Published var connectedGoogleAccount: String?
    @Published var calendarAccessGranted: Bool = false
    @Published var notificationsGranted: Bool = false

    private let notificationService = NotificationService.shared
    private let calendarService = CalendarService.shared

    init() {
        self.isOnboarded = UserDefaults.standard.bool(forKey: "hasOnboarded")
        self.connectedGoogleAccount = UserDefaults.standard.string(forKey: "googleAccount")
    }

    func completeOnboarding() {
        UserDefaults.standard.set(true, forKey: "hasOnboarded")
        isOnboarded = true
    }

    func requestPermissions() async {
        calendarAccessGranted = await calendarService.requestAccess()
        notificationsGranted = await notificationService.requestAuthorization()
    }
}
