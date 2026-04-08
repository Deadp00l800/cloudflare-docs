import SwiftUI

// MARK: - AddTaskView

struct AddTaskView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = TasksViewModel()

    @State private var title = ""
    @State private var description = ""
    @State private var hasDeadline = false
    @State private var deadline = Calendar.current.date(byAdding: .day, value: 3, to: Date()) ?? Date()
    @State private var priority: Priority = .medium
    @State private var estimatedHours = 1.0
    @State private var tags = ""
    @State private var reminders = ReminderBenchmark.taskDefaults
    @State private var autoScheduleAfterSave = true
    @State private var isSaving = false
    @State private var useNLP = false
    @State private var naturalLanguageInput = ""

    var body: some View {
        NavigationStack {
            Form {
                // NLP Quick Entry
                Section {
                    Toggle("Describe task naturally", isOn: $useNLP)
                    if useNLP {
                        VStack(alignment: .leading, spacing: 8) {
                            TextEditor(text: $naturalLanguageInput)
                                .frame(minHeight: 60)
                            Text("Example: \"Finish report by Friday, estimate 3 hours, high priority\"")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Quick Entry")
                } footer: {
                    if useNLP {
                        Text("Momentum will extract the deadline, duration, and priority automatically.")
                    }
                }

                if !useNLP {
                    // Manual entry
                    Section("Task") {
                        TextField("Task title", text: $title)
                        TextEditor(text: $description)
                            .frame(minHeight: 60)
                            .overlay(alignment: .topLeading) {
                                if description.isEmpty {
                                    Text("Description (optional)")
                                        .foregroundStyle(.tertiary)
                                        .padding(.top, 8)
                                        .padding(.leading, 4)
                                        .allowsHitTesting(false)
                                }
                            }
                    }

                    Section("Priority & Effort") {
                        Picker("Priority", selection: $priority) {
                            ForEach(Priority.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        HStack {
                            Text("Estimated time")
                            Spacer()
                            Text(formatHours(estimatedHours))
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $estimatedHours, in: 0.25...40, step: 0.25)
                        TextField("Tags (comma-separated)", text: $tags)
                            .font(.caption)
                    }

                    Section("Deadline") {
                        Toggle("Has deadline", isOn: $hasDeadline)
                        if hasDeadline {
                            DatePicker("Due date", selection: $deadline, displayedComponents: [.date, .hourAndMinute])
                        }
                    }

                    Section("Reminders") {
                        ForEach($reminders) { $reminder in
                            Toggle(reminder.label, isOn: $reminder.isEnabled)
                        }
                    }
                }

                Section {
                    Toggle("Auto-schedule focus blocks", isOn: $autoScheduleAfterSave)
                } header: {
                    Text("Smart Scheduling")
                } footer: {
                    Text("Momentum will find free slots in your calendar and block them for this task.")
                }
            }
            .navigationTitle("New Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(isFormInvalid || isSaving)
                }
            }
        }
    }

    private var isFormInvalid: Bool {
        if useNLP { return naturalLanguageInput.trimmingCharacters(in: .whitespaces).isEmpty }
        return title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private func save() {
        isSaving = true

        if useNLP {
            let trimmed = naturalLanguageInput.trimmingCharacters(in: .whitespaces)
            viewModel.createTask(from: trimmed)
            if autoScheduleAfterSave, let task = viewModel.tasks.first {
                Task {
                    await viewModel.autoSchedule(task)
                    isSaving = false
                    dismiss()
                }
            } else {
                isSaving = false
                dismiss()
            }
            return
        }

        var task = MomentumTask(
            title: title.trimmingCharacters(in: .whitespaces),
            description: description.isEmpty ? nil : description,
            deadline: hasDeadline ? deadline : nil,
            estimatedDuration: estimatedHours * 3600,
            priority: priority,
            tags: tags.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty },
            reminders: reminders.filter { $0.isEnabled }
        )

        viewModel.saveTask(task)

        if autoScheduleAfterSave {
            Task {
                await viewModel.autoSchedule(task)
                isSaving = false
                dismiss()
            }
        } else {
            isSaving = false
            dismiss()
        }
    }

    private func formatHours(_ h: Double) -> String {
        if h < 1 { return "\(Int(h * 60))m" }
        let whole = Int(h)
        let frac = h - Double(whole)
        if frac == 0 { return "\(whole)h" }
        return "\(whole)h \(Int(frac * 60))m"
    }
}
