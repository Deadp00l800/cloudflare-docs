import SwiftUI

// MARK: - MeetingDetailView

struct MeetingDetailView: View {
    let meeting: Meeting
    @StateObject private var meetingsVM = MeetingsViewModel()
    @State private var editedMeeting: Meeting
    @State private var isEditing = false
    @Environment(\.dismiss) private var dismiss

    init(meeting: Meeting) {
        self.meeting = meeting
        self._editedMeeting = State(initialValue: meeting)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {

                // Header
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: meeting.source.icon)
                            .foregroundStyle(.secondary)
                        Text(meeting.source.rawValue)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        PriorityBadge(priority: meeting.priority)
                    }
                    Text(meeting.title)
                        .font(.largeTitle.bold())

                    // Time block
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(meeting.startDate, style: .date)
                                .font(.headline)
                            HStack {
                                Text(meeting.startDate, format: .dateTime.hour().minute())
                                Text("–")
                                Text(meeting.endDate, format: .dateTime.hour().minute())
                            }
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(formatDuration(meeting.duration))
                            .font(.caption)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(.blue.opacity(0.12))
                            .clipShape(Capsule())
                    }
                }
                .padding()
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))

                // Join Button
                if let link = meeting.videoLink, let url = URL(string: link) {
                    Button {
                        UIApplication.shared.open(url)
                    } label: {
                        HStack {
                            Image(systemName: "video.fill")
                            Text("Join Video Call")
                                .font(.headline)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(.blue)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                }

                // Location
                if let location = meeting.location {
                    DetailSection(title: "Location", icon: "location.fill") {
                        Text(location)
                            .font(.body)
                    }
                }

                // Attendees
                if !meeting.attendees.isEmpty {
                    DetailSection(title: "Attendees (\(meeting.attendees.count))", icon: "person.2.fill") {
                        ForEach(meeting.attendees) { attendee in
                            HStack {
                                Circle()
                                    .fill(.blue.opacity(0.2))
                                    .frame(width: 36, height: 36)
                                    .overlay(
                                        Text(attendee.name.prefix(1).uppercased())
                                            .font(.headline)
                                            .foregroundStyle(.blue)
                                    )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(attendee.name)
                                        .font(.subheadline.bold())
                                    Text(attendee.email)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if attendee.isOrganizer {
                                    Text("Organizer")
                                        .font(.caption)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 2)
                                        .background(.orange.opacity(0.15))
                                        .foregroundStyle(.orange)
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }
                }

                // Notes
                DetailSection(title: "Notes", icon: "note.text") {
                    if let notes = meeting.notes, !notes.isEmpty {
                        Text(notes)
                            .font(.body)
                    } else {
                        Text("No notes yet. Tap edit to add.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .italic()
                    }
                }

                // Reminders
                DetailSection(title: "Reminders", icon: "bell.fill") {
                    ForEach(meeting.reminders) { reminder in
                        HStack {
                            Image(systemName: reminder.isEnabled ? "bell.fill" : "bell.slash")
                                .foregroundStyle(reminder.isEnabled ? .blue : .secondary)
                            Text(reminder.label)
                            Spacer()
                            Image(systemName: reminder.isEnabled ? "checkmark" : "")
                                .foregroundStyle(.green)
                        }
                        .font(.subheadline)
                    }
                }

                // Status badge
                HStack {
                    Spacer()
                    Text(meeting.statusLabel)
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(statusColor.opacity(0.15))
                        .foregroundStyle(statusColor)
                        .clipShape(Capsule())
                    Spacer()
                }
            }
            .padding()
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Edit") { isEditing = true }
            }
        }
        .sheet(isPresented: $isEditing) {
            AddMeetingView(existingMeeting: meeting)
        }
    }

    private var statusColor: Color {
        switch meeting.statusLabel {
        case "Starting Soon": return .orange
        case "In Progress": return .green
        case "Completed": return .secondary
        default: return .blue
        }
    }

    private func formatDuration(_ interval: TimeInterval) -> String {
        let minutes = Int(interval / 60)
        if minutes < 60 { return "\(minutes)m" }
        let h = minutes / 60, m = minutes % 60
        return m > 0 ? "\(h)h \(m)m" : "\(h)h"
    }
}

// MARK: - DetailSection

struct DetailSection<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon)
                .font(.headline)
                .foregroundStyle(.secondary)
            content()
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
    }
}
