import SwiftUI
import GoogleSignIn

// MARK: - SettingsView

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var auth = GoogleAuthService.shared
    @StateObject private var syncService = SyncService.shared
    @StateObject private var notificationService = NotificationService.shared

    @State private var showSignIn = false
    @State private var briefingHour = 8
    @State private var briefingEnabled = true
    @State private var isSyncing = false

    var body: some View {
        NavigationStack {
            Form {

                // MARK: Accounts
                Section("Connected Accounts") {
                    // Google Account
                    HStack {
                        Image(systemName: "g.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.red)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Google Account")
                                .font(.subheadline.bold())
                            if let email = UserDefaults.standard.string(forKey: "googleAccount") {
                                Text(email)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("Not connected")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if auth.isSignedIn {
                            Button("Sign Out", role: .destructive) {
                                auth.signOut()
                            }
                            .font(.caption)
                        } else {
                            Button("Connect") { showSignIn = true }
                                .font(.caption)
                                .buttonStyle(.bordered)
                        }
                    }

                    // iCalendar
                    HStack {
                        Image(systemName: "calendar")
                            .font(.title2)
                            .foregroundStyle(.blue)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("iCalendar")
                                .font(.subheadline.bold())
                            Text(appState.calendarAccessGranted ? "Access granted" : "Not authorized")
                                .font(.caption)
                                .foregroundStyle(appState.calendarAccessGranted ? .green : .secondary)
                        }
                        Spacer()
                        if !appState.calendarAccessGranted {
                            Button("Allow") {
                                Task { await appState.requestPermissions() }
                            }
                            .font(.caption)
                            .buttonStyle(.bordered)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        }
                    }

                    // Notifications
                    HStack {
                        Image(systemName: "bell.fill")
                            .font(.title2)
                            .foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Notifications")
                                .font(.subheadline.bold())
                            Text(appState.notificationsGranted ? "Enabled" : "Not authorized")
                                .font(.caption)
                                .foregroundStyle(appState.notificationsGranted ? .green : .secondary)
                        }
                        Spacer()
                        if !appState.notificationsGranted {
                            Button("Allow") {
                                Task { await appState.requestPermissions() }
                            }
                            .font(.caption)
                            .buttonStyle(.bordered)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        }
                    }
                }

                // MARK: Sync
                Section("Sync") {
                    HStack {
                        Text("Last synced")
                        Spacer()
                        if let last = syncService.lastSyncDate {
                            Text(last, style: .relative)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("Never")
                                .foregroundStyle(.secondary)
                        }
                    }

                    Button {
                        Task {
                            isSyncing = true
                            await syncService.syncAll()
                            isSyncing = false
                        }
                    } label: {
                        HStack {
                            if isSyncing || syncService.isSyncing {
                                ProgressView()
                                    .padding(.trailing, 4)
                            }
                            Text(syncService.isSyncing ? "Syncing…" : "Sync Now")
                        }
                    }
                    .disabled(syncService.isSyncing)

                    Toggle("Gmail meeting detection", isOn: .constant(auth.isSignedIn))
                        .disabled(true)
                        .foregroundStyle(auth.isSignedIn ? .primary : .secondary)
                }

                // MARK: Notifications
                Section("Notifications") {
                    Toggle("Daily briefing", isOn: $briefingEnabled)
                        .onChange(of: briefingEnabled) { _, enabled in
                            if enabled {
                                Task { await NotificationService.shared.scheduleDailyBriefing(hour: briefingHour) }
                            } else {
                                Task { await NotificationService.shared.cancelNotifications(for: "daily-briefing") }
                            }
                        }

                    if briefingEnabled {
                        Picker("Briefing time", selection: $briefingHour) {
                            ForEach(5..<12) { h in
                                Text(formatHour(h)).tag(h)
                            }
                        }
                        .onChange(of: briefingHour) { _, h in
                            Task { await NotificationService.shared.scheduleDailyBriefing(hour: h) }
                        }
                    }
                }

                // MARK: About
                Section("About") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Build")
                        Spacer()
                        Text("1")
                            .foregroundStyle(.secondary)
                    }
                    Link("Privacy Policy", destination: URL(string: "https://example.com/privacy")!)
                    Link("Terms of Service", destination: URL(string: "https://example.com/terms")!)
                }

                // MARK: Danger Zone
                Section("Data") {
                    Button("Reset All Data", role: .destructive) {
                        // Confirm before clearing
                    }
                }
            }
            .navigationTitle("Settings")
        }
        .sheet(isPresented: $showSignIn) {
            GoogleSignInSheetView()
        }
    }

    private func formatHour(_ h: Int) -> String {
        let ampm = h < 12 ? "AM" : "PM"
        let h12 = h == 0 ? 12 : h
        return "\(h12):00 \(ampm)"
    }
}

// MARK: - GoogleSignInSheetView

struct GoogleSignInSheetView: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIViewController {
        let vc = UIViewController()
        Task { @MainActor in
            do {
                try await GoogleAuthService.shared.signIn(presenting: vc)
                dismiss()
            } catch {
                dismiss()
            }
        }
        return vc
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}
