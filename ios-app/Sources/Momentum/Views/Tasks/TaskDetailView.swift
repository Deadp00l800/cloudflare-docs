import SwiftUI

// MARK: - TaskDetailView

struct TaskDetailView: View {
    let task: MomentumTask
    @StateObject private var viewModel = TasksViewModel()
    @State private var isEditing = false
    @State private var showBlockPicker = false
    @State private var newBlockStart = Date()
    @State private var newBlockEnd = Date().addingTimeInterval(3600)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {

                // Header card
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        PriorityBadge(priority: task.priority)
                        Spacer()
                        Button {
                            viewModel.toggleComplete(task)
                        } label: {
                            Label(
                                task.isCompleted ? "Mark Incomplete" : "Mark Complete",
                                systemImage: task.isCompleted ? "xmark.circle" : "checkmark.circle.fill"
                            )
                            .font(.subheadline)
                        }
                        .buttonStyle(.bordered)
                        .tint(task.isCompleted ? .secondary : .green)
                    }

                    Text(task.title)
                        .font(.largeTitle.bold())
                        .strikethrough(task.isCompleted)

                    if let desc = task.description, !desc.isEmpty {
                        Text(desc)
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }

                    // Tags
                    if !task.tags.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(task.tags, id: \.self) { tag in
                                    Text("#\(tag)")
                                        .font(.caption.bold())
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(.blue.opacity(0.12))
                                        .foregroundStyle(.blue)
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }
                }
                .padding()
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))

                // Progress + Deadline
                DetailSection(title: "Progress", icon: "chart.pie.fill") {
                    VStack(spacing: 12) {
                        ProgressView(value: task.completionPercentage)
                            .tint(.blue)
                        HStack {
                            VStack(alignment: .leading) {
                                Text("Scheduled").font(.caption).foregroundStyle(.secondary)
                                Text(formatDuration(task.totalScheduledTime)).font(.headline)
                            }
                            Spacer()
                            VStack(alignment: .center) {
                                Text("Estimated").font(.caption).foregroundStyle(.secondary)
                                Text(formatDuration(task.estimatedDuration)).font(.headline)
                            }
                            Spacer()
                            VStack(alignment: .trailing) {
                                Text("Remaining").font(.caption).foregroundStyle(.secondary)
                                Text(formatDuration(task.remainingTime)).font(.headline)
                                    .foregroundStyle(task.remainingTime > 0 ? .primary : .green)
                            }
                        }
                        if let deadline = task.deadline {
                            Divider()
                            HStack {
                                Image(systemName: task.isOverdue ? "exclamationmark.circle.fill" : "clock")
                                    .foregroundStyle(task.isOverdue ? .red : .orange)
                                Text(task.isOverdue ? "Overdue" : "Due:")
                                    .foregroundStyle(task.isOverdue ? .red : .secondary)
                                Text(deadline, style: .date)
                                    .foregroundStyle(task.isOverdue ? .red : .primary)
                                Spacer()
                                Text(deadline, style: .relative)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                // Scheduled Blocks
                DetailSection(title: "Focus Blocks (\(task.scheduledBlocks.count))", icon: "calendar.badge.clock") {
                    VStack(spacing: 8) {
                        ForEach(task.scheduledBlocks) { block in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(block.startDate, style: .date).font(.subheadline.bold())
                                    HStack {
                                        Text(block.startDate, format: .dateTime.hour().minute())
                                        Text("–")
                                        Text(block.endDate, format: .dateTime.hour().minute())
                                    }
                                    .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(formatDuration(block.duration))
                                    .font(.caption)
                                    .padding(6)
                                    .background(.blue.opacity(0.1))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                Button {
                                    viewModel.removeBlock(block, from: task)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            if block.id != task.scheduledBlocks.last?.id { Divider() }
                        }

                        if task.scheduledBlocks.isEmpty {
                            Text("No focus blocks scheduled yet.")
                                .foregroundStyle(.secondary)
                                .italic()
                        }

                        HStack {
                            Button {
                                Task { await viewModel.autoSchedule(task) }
                            } label: {
                                Label("Auto-Schedule", systemImage: "wand.and.stars")
                            }
                            .buttonStyle(.bordered)

                            Button { showBlockPicker = true } label: {
                                Label("Manual Block", systemImage: "calendar.badge.plus")
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }

                // Reminders
                if !task.reminders.isEmpty {
                    DetailSection(title: "Reminders", icon: "bell.fill") {
                        ForEach(task.reminders) { reminder in
                            HStack {
                                Image(systemName: reminder.isEnabled ? "bell.fill" : "bell.slash")
                                    .foregroundStyle(reminder.isEnabled ? .blue : .secondary)
                                Text(reminder.label)
                                Spacer()
                            }
                            .font(.subheadline)
                        }
                    }
                }
            }
            .padding()
        }
        .navigationTitle("Task")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Edit") { isEditing = true }
            }
        }
        .sheet(isPresented: $showBlockPicker) {
            manualBlockSheet
        }
        .sheet(isPresented: $isEditing) {
            AddTaskView()
        }
    }

    private var manualBlockSheet: some View {
        NavigationStack {
            Form {
                Section("Focus Block") {
                    DatePicker("Start", selection: $newBlockStart, displayedComponents: [.date, .hourAndMinute])
                    DatePicker("End", selection: $newBlockEnd, in: newBlockStart..., displayedComponents: [.date, .hourAndMinute])
                    Text("Duration: \(formatDuration(newBlockEnd.timeIntervalSince(newBlockStart)))")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Add Focus Block")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showBlockPicker = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        Task {
                            let block = TimeBlock(startDate: newBlockStart, endDate: newBlockEnd)
                            await viewModel.addManualBlock(block, to: task)
                            showBlockPicker = false
                        }
                    }
                }
            }
        }
    }

    private func formatDuration(_ t: TimeInterval) -> String {
        let minutes = Int(t / 60)
        if minutes < 60 { return "\(minutes)m" }
        let h = minutes / 60, m = minutes % 60
        return m > 0 ? "\(h)h \(m)m" : "\(h)h"
    }
}
