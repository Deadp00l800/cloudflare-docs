import SwiftUI

// MARK: - DashboardView

struct DashboardView: View {
    @ObservedObject var viewModel: DashboardViewModel
    @State private var showAddMeeting = false
    @State private var showAddTask = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {

                    // MARK: Greeting Header
                    greetingHeader

                    // MARK: Next Meeting Countdown
                    if let next = viewModel.nextMeeting {
                        NextMeetingCard(meeting: next)
                            .padding(.horizontal)
                    }

                    // MARK: Quick Stats
                    quickStatsRow
                        .padding(.horizontal)

                    // MARK: Coach Insights
                    if !viewModel.topInsights.isEmpty {
                        SectionHeader(title: "Coach Insights", icon: "brain.head.profile")
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(viewModel.topInsights) { insight in
                                    InsightCard(insight: insight)
                                        .frame(width: 280)
                                }
                            }
                            .padding(.horizontal)
                        }
                    }

                    // MARK: Today's Meetings
                    if !viewModel.todayMeetings.isEmpty {
                        SectionHeader(title: "Today's Meetings", icon: "video.fill")
                            .padding(.horizontal)
                        ForEach(viewModel.todayMeetings) { meeting in
                            NavigationLink(destination: MeetingDetailView(meeting: meeting)) {
                                MeetingRowCard(meeting: meeting)
                                    .padding(.horizontal)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // MARK: Active Tasks (top 5)
                    if !viewModel.activeTasks.isEmpty {
                        SectionHeader(title: "Priority Tasks", icon: "checkmark.circle.fill")
                            .padding(.horizontal)
                        ForEach(viewModel.activeTasks.prefix(5)) { task in
                            NavigationLink(destination: TaskDetailView(task: task)) {
                                TaskRowCard(task: task)
                                    .padding(.horizontal)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Spacer(minLength: 40)
                }
                .padding(.top)
            }
            .navigationTitle(viewModel.greeting)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    if viewModel.isSyncing {
                        ProgressView()
                            .scaleEffect(0.8)
                    } else {
                        Button {
                            Task { await viewModel.syncNow() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                    }
                    Menu {
                        Button { showAddMeeting = true } label: {
                            Label("New Meeting", systemImage: "video.badge.plus")
                        }
                        Button { showAddTask = true } label: {
                            Label("New Task", systemImage: "plus.circle")
                        }
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAddMeeting) {
                AddMeetingView()
            }
            .sheet(isPresented: $showAddTask) {
                AddTaskView()
            }
        }
    }

    // MARK: - Subviews

    private var greetingHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            let formatter = DateFormatter()
            let _ = { formatter.dateFormat = "EEEE, MMMM d" }()
            Text(formatter.string(from: Date()))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal)
    }

    private var quickStatsRow: some View {
        HStack(spacing: 12) {
            StatCard(
                value: "\(viewModel.todayMeetings.count)",
                label: "Meetings Today",
                icon: "video.fill",
                color: .blue
            )
            StatCard(
                value: "\(viewModel.overdueTaskCount)",
                label: "Overdue",
                icon: "exclamationmark.circle.fill",
                color: viewModel.overdueTaskCount > 0 ? .red : .green
            )
            StatCard(
                value: "\(Int(viewModel.todayTasksCompletionRate * 100))%",
                label: "Done Today",
                icon: "chart.pie.fill",
                color: .purple
            )
        }
    }
}

// MARK: - Supporting Components

struct SectionHeader: View {
    let title: String
    let icon: String

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundStyle(.secondary)
            Text(title)
                .font(.headline)
        }
    }
}

struct StatCard: View {
    let value: String
    let label: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
            Text(value)
                .font(.title2.bold())
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct NextMeetingCard: View {
    let meeting: Meeting

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("NEXT UP")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                Text(meeting.title)
                    .font(.headline)
                HStack {
                    Image(systemName: "clock")
                    Text(meeting.startDate, style: .relative)
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            Spacer()
            if meeting.videoLink != nil {
                Button {
                    if let url = meeting.videoLink.flatMap({ URL(string: $0) }) {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Label("Join", systemImage: "video.fill")
                        .font(.subheadline.bold())
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(.blue)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
            }
        }
        .padding()
        .background(.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(.blue.opacity(0.25), lineWidth: 1))
    }
}

struct InsightCard: View {
    let insight: CoachInsight
    @StateObject private var coach = CoachService.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: insight.type.icon)
                    .foregroundStyle(Color(insight.type.color))
                Text(insight.title)
                    .font(.subheadline.bold())
                Spacer()
                Button {
                    coach.dismissInsight(insight)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
            Text(insight.body)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(3)
            if let action = insight.actionLabel {
                Text(action)
                    .font(.caption.bold())
                    .foregroundStyle(.blue)
            }
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct MeetingRowCard: View {
    let meeting: Meeting

    var body: some View {
        HStack(spacing: 12) {
            // Time column
            VStack(alignment: .center, spacing: 2) {
                Text(meeting.startDate, format: .dateTime.hour().minute())
                    .font(.caption.bold())
                    .foregroundStyle(.primary)
                Rectangle()
                    .frame(width: 2, height: 20)
                    .foregroundStyle(.secondary.opacity(0.3))
                Text(meeting.endDate, format: .dateTime.hour().minute())
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 50)

            // Content
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Image(systemName: meeting.source.icon)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(meeting.title)
                        .font(.subheadline.bold())
                        .lineLimit(1)
                    Spacer()
                    PriorityBadge(priority: meeting.priority)
                }
                if let location = meeting.location {
                    Label(location, systemImage: "location.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if !meeting.attendees.isEmpty {
                    Label("\(meeting.attendees.count) attendees", systemImage: "person.2.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 8)

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}

struct TaskRowCard: View {
    let task: MomentumTask

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .strokeBorder(Color(task.priority.color), lineWidth: 2)
                .frame(width: 22, height: 22)

            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .font(.subheadline.bold())
                    .lineLimit(1)
                if let deadline = task.deadline {
                    HStack {
                        Image(systemName: task.isOverdue ? "exclamationmark.circle.fill" : "clock")
                            .foregroundStyle(task.isOverdue ? .red : .secondary)
                        Text(deadline, style: .relative)
                            .foregroundStyle(task.isOverdue ? .red : .secondary)
                    }
                    .font(.caption)
                }
            }

            Spacer()

            // Progress ring
            ZStack {
                Circle()
                    .stroke(.secondary.opacity(0.2), lineWidth: 3)
                Circle()
                    .trim(from: 0, to: task.completionPercentage)
                    .stroke(.blue, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 28, height: 28)

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}

struct PriorityBadge: View {
    let priority: Priority
    var body: some View {
        Text(priority.rawValue)
            .font(.caption2.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color(priority.color).opacity(0.15))
            .foregroundStyle(Color(priority.color))
            .clipShape(Capsule())
    }
}
