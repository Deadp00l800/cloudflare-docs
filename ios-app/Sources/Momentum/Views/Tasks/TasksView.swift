import SwiftUI

// MARK: - TasksView

struct TasksView: View {
    @ObservedObject var viewModel: TasksViewModel
    @State private var showAddTask = false
    @State private var quickTaskText = ""
    @FocusState private var quickTaskFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Stats bar
                HStack(spacing: 16) {
                    MiniStat(value: "\(viewModel.totalActive)", label: "Active", color: .blue)
                    Divider().frame(height: 28)
                    MiniStat(value: "\(viewModel.totalOverdue)", label: "Overdue", color: .red)
                    Divider().frame(height: 28)
                    MiniStat(value: "\(viewModel.completedToday)", label: "Done Today", color: .green)
                }
                .padding(.horizontal)
                .padding(.vertical, 10)
                .background(.regularMaterial)

                // Filter
                Picker("Filter", selection: $viewModel.filter) {
                    ForEach(TasksViewModel.TaskFilter.allCases, id: \.self) {
                        Text($0.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)

                if viewModel.tasks.isEmpty {
                    emptyState
                } else {
                    taskList
                }
            }
            .navigationTitle("Tasks")
            .searchable(text: $viewModel.searchText, prompt: "Search tasks")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showAddTask = true } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAddTask) {
                AddTaskView()
            }
            .safeAreaInset(edge: .bottom) {
                quickAddBar
            }
            .alert("Scheduling Error", isPresented: Binding(
                get: { viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.errorMessage = nil } }
            )) {
                Button("OK") { viewModel.errorMessage = nil }
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
        }
    }

    private var taskList: some View {
        List {
            ForEach(viewModel.tasks) { task in
                NavigationLink(destination: TaskDetailView(task: task)) {
                    TaskListRow(task: task, viewModel: viewModel)
                }
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        viewModel.deleteTask(task)
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    Button {
                        viewModel.toggleComplete(task)
                    } label: {
                        Label(task.isCompleted ? "Reopen" : "Done", systemImage: "checkmark.circle")
                    }
                    .tint(.green)
                }
                .swipeActions(edge: .leading) {
                    Button {
                        Task { await viewModel.autoSchedule(task) }
                    } label: {
                        Label("Schedule", systemImage: "calendar.badge.plus")
                    }
                    .tint(.blue)
                }
            }
        }
        .listStyle(.insetGrouped)
        .overlay {
            if viewModel.isScheduling {
                ProgressView("Scheduling…")
                    .padding()
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
            }
        }
    }

    private var quickAddBar: some View {
        HStack {
            TextField("Quick add task…", text: $quickTaskText)
                .focused($quickTaskFocused)
                .onSubmit {
                    if !quickTaskText.isEmpty {
                        viewModel.createTask(from: quickTaskText)
                        quickTaskText = ""
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))

            Button {
                if !quickTaskText.isEmpty {
                    viewModel.createTask(from: quickTaskText)
                    quickTaskText = ""
                }
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.title2)
                    .foregroundStyle(quickTaskText.isEmpty ? .secondary : .blue)
            }
            .disabled(quickTaskText.isEmpty)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.regularMaterial)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.badge.questionmark")
                .font(.system(size: 60))
                .foregroundStyle(.secondary)
            Text("No Tasks")
                .font(.title2.bold())
            Text("Use the quick-add bar below or tap + to create a task with smart scheduling.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - TaskListRow

struct TaskListRow: View {
    let task: MomentumTask
    @ObservedObject var viewModel: TasksViewModel

    var body: some View {
        HStack(spacing: 12) {
            Button {
                viewModel.toggleComplete(task)
            } label: {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(task.isCompleted ? .green : Color(task.priority.color))
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                Text(task.title)
                    .font(.subheadline.bold())
                    .strikethrough(task.isCompleted)
                    .lineLimit(2)

                HStack(spacing: 8) {
                    if let deadline = task.deadline {
                        Label(deadline, style: .relative)
                            .foregroundStyle(task.isOverdue ? .red : .secondary)
                    }
                    if !task.scheduledBlocks.isEmpty {
                        Label("\(task.scheduledBlocks.count) block(s)", systemImage: "calendar.badge.clock")
                            .foregroundStyle(.blue)
                    }
                }
                .font(.caption)

                // Progress bar
                if task.scheduledBlocks.count > 0 {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(.secondary.opacity(0.2)).frame(height: 4)
                            Capsule().fill(.blue).frame(width: geo.size.width * task.completionPercentage, height: 4)
                        }
                    }
                    .frame(height: 4)
                }
            }

            Spacer()

            if viewModel.isScheduling && viewModel.schedulingTaskID == task.id {
                ProgressView().scaleEffect(0.7)
            } else {
                PriorityBadge(priority: task.priority)
            }
        }
        .padding(.vertical, 4)
    }
}

struct MiniStat: View {
    let value: String
    let label: String
    let color: Color

    var body: some View {
        VStack(spacing: 2) {
            Text(value).font(.headline.bold()).foregroundStyle(color)
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
    }
}
