import SwiftUI

// MARK: - OnboardingView

struct OnboardingView: View {
    @EnvironmentObject var appState: AppState
    @State private var currentPage = 0
    @State private var isRequestingPermissions = false

    private let pages: [OnboardingPage] = [
        OnboardingPage(
            icon: "calendar.badge.clock",
            color: .blue,
            title: "Never Miss a Meeting",
            description: "Momentum syncs your iCalendar, Google Calendar, and Gmail to automatically detect and track every meeting and deadline."
        ),
        OnboardingPage(
            icon: "brain.head.profile",
            color: .purple,
            title: "Your Proactive Coach",
            description: "Get smart reminders, conflict alerts, and daily briefings. Momentum coaches you to stay ahead—not just catch up."
        ),
        OnboardingPage(
            icon: "wand.and.stars",
            color: .orange,
            title: "Smart Scheduling",
            description: "Tell Momentum what you need to do and it carves out focus time in your calendar automatically, respecting your working hours."
        ),
        OnboardingPage(
            icon: "bell.badge.fill",
            color: .red,
            title: "Layered Reminders",
            description: "1 day, 1 hour, 15 minutes, 5 minutes before—customizable notification benchmarks so you're always prepared."
        )
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Page content
            TabView(selection: $currentPage) {
                ForEach(pages.indices, id: \.self) { i in
                    pageView(pages[i]).tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            // Bottom actions
            VStack(spacing: 16) {
                if currentPage == pages.count - 1 {
                    // Final page: request permissions + finish
                    Button {
                        Task {
                            isRequestingPermissions = true
                            await appState.requestPermissions()
                            isRequestingPermissions = false
                            appState.completeOnboarding()
                        }
                    } label: {
                        HStack {
                            if isRequestingPermissions { ProgressView().padding(.trailing, 4) }
                            Text("Get Started")
                                .font(.headline)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(.blue)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .disabled(isRequestingPermissions)

                    Button("Skip Setup") {
                        appState.completeOnboarding()
                    }
                    .foregroundStyle(.secondary)
                } else {
                    Button("Next") {
                        withAnimation { currentPage += 1 }
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.blue)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))

                    Button("Skip") {
                        appState.completeOnboarding()
                    }
                    .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
        .background(Color(.systemGroupedBackground))
    }

    private func pageView(_ page: OnboardingPage) -> some View {
        VStack(spacing: 32) {
            Spacer()
            ZStack {
                Circle()
                    .fill(page.color.opacity(0.12))
                    .frame(width: 140, height: 140)
                Image(systemName: page.icon)
                    .font(.system(size: 60))
                    .foregroundStyle(page.color)
            }
            VStack(spacing: 16) {
                Text(page.title)
                    .font(.largeTitle.bold())
                    .multilineTextAlignment(.center)
                Text(page.description)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            Spacer()
        }
    }
}

struct OnboardingPage {
    let icon: String
    let color: Color
    let title: String
    let description: String
}
