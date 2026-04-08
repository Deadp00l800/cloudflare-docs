import SwiftUI

// MARK: - MeetingsView

struct MeetingsView: View {
    @ObservedObject var viewModel: MeetingsViewModel
    @State private var showAddMeeting = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Filter picker
                Picker("Filter", selection: $viewModel.filter) {
                    ForEach(MeetingsViewModel.MeetingFilter.allCases, id: \.self) {
                        Text($0.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .padding()

                if viewModel.isLoading {
                    ProgressView("Syncing…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if viewModel.meetings.isEmpty {
                    emptyState
                } else {
                    meetingsList
                }
            }
            .navigationTitle("Meetings")
            .searchable(text: $viewModel.searchText, prompt: "Search meetings")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showAddMeeting = true } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAddMeeting) {
                AddMeetingView()
            }
        }
    }

    private var meetingsList: some View {
        List {
            ForEach(viewModel.groupedMeetings, id: \.key) { group in
                Section(group.key) {
                    ForEach(group.meetings) { meeting in
                        NavigationLink(destination: MeetingDetailView(meeting: meeting)) {
                            MeetingListRow(meeting: meeting)
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                Task { await viewModel.deleteMeeting(meeting) }
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            Button {
                                viewModel.toggleComplete(meeting)
                            } label: {
                                Label(meeting.isCompleted ? "Reopen" : "Done", systemImage: "checkmark.circle")
                            }
                            .tint(.green)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "video.slash")
                .font(.system(size: 60))
                .foregroundStyle(.secondary)
            Text("No Meetings")
                .font(.title2.bold())
            Text("Tap + to add a meeting, or sync your calendars in Settings.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Add Meeting") { showAddMeeting = true }
                .buttonStyle(.borderedProminent)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - MeetingListRow

struct MeetingListRow: View {
    let meeting: Meeting

    var body: some View {
        HStack(spacing: 12) {
            // Left accent bar by priority
            RoundedRectangle(cornerRadius: 2)
                .frame(width: 4)
                .foregroundStyle(Color(meeting.priority.color))

            VStack(alignment: .leading, spacing: 4) {
                Text(meeting.title)
                    .font(.headline)
                    .lineLimit(1)
                HStack(spacing: 8) {
                    Label(meeting.startDate.formatted(.dateTime.hour().minute()),
                          systemImage: "clock")
                    if let loc = meeting.location {
                        Label(loc, systemImage: "location.fill")
                            .lineLimit(1)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Image(systemName: meeting.source.icon)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if meeting.isCompleted {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else if meeting.videoLink != nil {
                    Image(systemName: "video.fill")
                        .foregroundStyle(.blue)
                        .font(.caption)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
