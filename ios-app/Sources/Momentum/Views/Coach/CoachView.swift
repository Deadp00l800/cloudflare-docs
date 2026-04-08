import SwiftUI

// MARK: - CoachView

struct CoachView: View {
    @StateObject private var coachService = CoachService.shared
    @State private var showWorkingHours = false

    var body: some View {
        NavigationStack {
            Group {
                if coachService.insights.filter({ !$0.isDismissed }).isEmpty {
                    emptyState
                } else {
                    insightsList
                }
            }
            .navigationTitle("Coach")
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button {
                        Task { await coachService.analyzeAndCoach() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    Button { showWorkingHours = true } label: {
                        Image(systemName: "clock.badge.gear")
                    }
                }
            }
            .sheet(isPresented: $showWorkingHours) {
                WorkingHoursView()
            }
        }
    }

    // MARK: - Insights List

    private var insightsList: some View {
        List {
            ForEach(InsightType.allCases, id: \.self) { type in
                let typeInsights = coachService.insights.filter {
                    $0.type == type && !$0.isDismissed
                }
                if !typeInsights.isEmpty {
                    Section(sectionTitle(for: type)) {
                        ForEach(typeInsights) { insight in
                            InsightRow(insight: insight)
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        coachService.dismissInsight(insight)
                                    } label: {
                                        Label("Dismiss", systemImage: "xmark")
                                    }
                                }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .refreshable {
            await coachService.analyzeAndCoach()
        }
    }

    private func sectionTitle(for type: InsightType) -> String {
        switch type {
        case .upcomingMeeting:     return "Upcoming Meetings"
        case .taskDeadline:        return "Deadlines"
        case .scheduleConflict:    return "Conflicts"
        case .preparationReminder: return "Prepare"
        case .focusBlock:          return "Focus Time"
        case .overdue:             return "Overdue"
        case .dailyBriefing:       return "Today's Briefing"
        case .weeklyReview:        return "Weekly Review"
        }
    }

    private var emptyState: some View {
        VStack(spacing: 20) {
            Image(systemName: "brain.head.profile")
                .font(.system(size: 64))
                .foregroundStyle(.blue.opacity(0.5))
            Text("All Clear!")
                .font(.title.bold())
            Text("Your coach has no new insights right now. Check back later or pull to refresh.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 40)
            Button {
                Task { await coachService.analyzeAndCoach() }
            } label: {
                Label("Analyze Now", systemImage: "arrow.clockwise")
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - InsightRow

struct InsightRow: View {
    let insight: CoachInsight
    @StateObject private var coach = CoachService.shared

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: insight.type.icon)
                .font(.title2)
                .foregroundStyle(Color(insight.type.color))
                .frame(width: 36)

            VStack(alignment: .leading, spacing: 6) {
                Text(insight.title)
                    .font(.subheadline.bold())
                Text(insight.body)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if let action = insight.actionLabel {
                    Button(action) {
                        // Action handled by navigation
                    }
                    .font(.caption.bold())
                    .foregroundStyle(.blue)
                    .buttonStyle(.plain)
                }

                Text(insight.createdAt, style: .relative)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - InsightType CaseIterable

extension InsightType: CaseIterable {
    static var allCases: [InsightType] = [
        .dailyBriefing, .scheduleConflict, .overdue, .taskDeadline,
        .upcomingMeeting, .preparationReminder, .focusBlock, .weeklyReview
    ]
}

// MARK: - WorkingHoursView

struct WorkingHoursView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var coach = CoachService.shared
    @State private var startHour: Int = 9
    @State private var endHour: Int = 18
    @State private var selectedDays: Set<Int> = [2, 3, 4, 5, 6]

    private let days = [(2, "Mon"), (3, "Tue"), (4, "Wed"), (5, "Thu"), (6, "Fri"), (7, "Sat"), (1, "Sun")]

    var body: some View {
        NavigationStack {
            Form {
                Section("Work Hours") {
                    Picker("Start", selection: $startHour) {
                        ForEach(5..<22) { h in
                            Text(formatHour(h)).tag(h)
                        }
                    }
                    Picker("End", selection: $endHour) {
                        ForEach((startHour+1)..<24) { h in
                            Text(formatHour(h)).tag(h)
                        }
                    }
                }

                Section("Work Days") {
                    HStack {
                        ForEach(days, id: \.0) { (num, label) in
                            Button {
                                if selectedDays.contains(num) { selectedDays.remove(num) }
                                else { selectedDays.insert(num) }
                            } label: {
                                Text(label)
                                    .font(.caption.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(selectedDays.contains(num) ? Color.blue : Color.secondary.opacity(0.15))
                                    .foregroundStyle(selectedDays.contains(num) ? .white : .primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Section {
                    Text("Focus blocks will only be scheduled within these hours, giving Momentum the best slots to help you focus.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Working Hours")
            .onAppear {
                startHour = coach.workingHours.startHour
                endHour = coach.workingHours.endHour
                selectedDays = Set(coach.workingHours.workDays)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        coach.saveWorkingHours(WorkingHours(
                            startHour: startHour,
                            endHour: endHour,
                            workDays: Array(selectedDays)
                        ))
                        dismiss()
                    }
                }
            }
        }
    }

    private func formatHour(_ h: Int) -> String {
        let ampm = h < 12 ? "AM" : "PM"
        let h12 = h == 0 ? 12 : (h > 12 ? h - 12 : h)
        return "\(h12):00 \(ampm)"
    }
}
