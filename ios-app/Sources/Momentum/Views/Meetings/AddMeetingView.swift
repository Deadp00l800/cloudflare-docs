import SwiftUI

// MARK: - AddMeetingView

struct AddMeetingView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = MeetingsViewModel()

    // Form state
    @State private var title = ""
    @State private var startDate = Date().rounded(to: 900)  // round to 15 min
    @State private var endDate = Date().rounded(to: 900).addingTimeInterval(3600)
    @State private var location = ""
    @State private var videoLink = ""
    @State private var notes = ""
    @State private var priority: Priority = .medium
    @State private var reminders = ReminderBenchmark.defaults
    @State private var attendeeEmail = ""
    @State private var attendees: [Attendee] = []
    @State private var isSaving = false

    let existingMeeting: Meeting?

    init(existingMeeting: Meeting? = nil) {
        self.existingMeeting = existingMeeting
    }

    var body: some View {
        NavigationStack {
            Form {
                // Basic Info
                Section("Meeting Details") {
                    TextField("Title", text: $title)
                    Picker("Priority", selection: $priority) {
                        ForEach(Priority.allCases, id: \.self) { p in
                            Text(p.rawValue).tag(p)
                        }
                    }
                }

                // Time
                Section("Time") {
                    DatePicker("Start", selection: $startDate, displayedComponents: [.date, .hourAndMinute])
                        .onChange(of: startDate) { _, new in
                            if endDate <= new { endDate = new.addingTimeInterval(3600) }
                        }
                    DatePicker("End", selection: $endDate, in: startDate..., displayedComponents: [.date, .hourAndMinute])
                    Text("Duration: \(formatDuration(endDate.timeIntervalSince(startDate)))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // Location
                Section("Location") {
                    TextField("Room, address, or building", text: $location)
                    TextField("Video link (Zoom, Meet, Teams…)", text: $videoLink)
                        .keyboardType(.URL)
                        .autocapitalization(.none)
                }

                // Attendees
                Section("Attendees") {
                    ForEach(attendees) { attendee in
                        HStack {
                            Text(attendee.name.isEmpty ? attendee.email : attendee.name)
                            Spacer()
                            if attendee.isOrganizer {
                                Image(systemName: "person.badge.key.fill")
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                    .onDelete { attendees.remove(atOffsets: $0) }

                    HStack {
                        TextField("Add attendee email", text: $attendeeEmail)
                            .keyboardType(.emailAddress)
                            .autocapitalization(.none)
                        Button {
                            guard !attendeeEmail.isEmpty else { return }
                            attendees.append(Attendee(name: "", email: attendeeEmail))
                            attendeeEmail = ""
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .foregroundStyle(.blue)
                        }
                    }
                }

                // Notes
                Section("Notes / Agenda") {
                    TextEditor(text: $notes)
                        .frame(minHeight: 80)
                }

                // Reminders
                Section("Reminder Benchmarks") {
                    ForEach($reminders) { $reminder in
                        Toggle(reminder.label, isOn: $reminder.isEnabled)
                    }
                }
            }
            .navigationTitle(existingMeeting == nil ? "New Meeting" : "Edit Meeting")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(title.isEmpty || isSaving)
                        .overlay { if isSaving { ProgressView().scaleEffect(0.7) } }
                }
            }
            .onAppear { populate() }
        }
    }

    private func populate() {
        guard let m = existingMeeting else { return }
        title = m.title
        startDate = m.startDate
        endDate = m.endDate
        location = m.location ?? ""
        videoLink = m.videoLink ?? ""
        notes = m.notes ?? ""
        priority = m.priority
        reminders = m.reminders
        attendees = m.attendees
    }

    private func save() {
        isSaving = true
        var meeting = existingMeeting ?? Meeting(
            title: title,
            startDate: startDate,
            endDate: endDate
        )
        meeting.title = title
        meeting.startDate = startDate
        meeting.endDate = endDate
        meeting.location = location.isEmpty ? nil : location
        meeting.videoLink = videoLink.isEmpty ? nil : videoLink
        meeting.notes = notes.isEmpty ? nil : notes
        meeting.priority = priority
        meeting.reminders = reminders
        meeting.attendees = attendees

        Task {
            await viewModel.saveMeeting(&meeting)
            isSaving = false
            dismiss()
        }
    }

    private func formatDuration(_ t: TimeInterval) -> String {
        let minutes = Int(t / 60)
        if minutes < 60 { return "\(minutes)m" }
        let h = minutes / 60, m = minutes % 60
        return m > 0 ? "\(h)h \(m)m" : "\(h)h"
    }
}

// MARK: - Date Rounding Extension

private extension Date {
    func rounded(to interval: TimeInterval) -> Date {
        let remainder = timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: interval)
        return addingTimeInterval(interval - remainder)
    }
}
