import SwiftUI

struct TaskListView: View {
    let activeTasks: [TaskItem]
    let completedTasks: [TaskItem]
    let onToggle: (TaskItem) -> Void
    let onDelete: (TaskItem) -> Void
    @AppStorage("completedTasksExpanded") private var completedExpanded = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if activeTasks.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "checkmark.circle")
                            .font(.system(size: 24, weight: .medium))
                            .foregroundStyle(TaskTheme.completedGreen.opacity(0.8))
                        Text("今天没有待办任务")
                            .font(TaskTheme.primaryFont)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 100)
                } else {
                    rows(activeTasks)
                }

                if !completedTasks.isEmpty {
                    DisclosureGroup(isExpanded: $completedExpanded) {
                        rows(completedTasks)
                    } label: {
                        Text("已完成 \(completedTasks.count) 项")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.horizontal, 12)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(TaskTheme.panelBackground)
        .frame(minHeight: TaskTheme.rowHeight, idealHeight: TaskTheme.listHeight, maxHeight: TaskTheme.listHeight)
    }

    private func rows(_ tasks: [TaskItem]) -> some View {
        ForEach(tasks) { task in
            TaskRowView(task: task, onToggle: { onToggle(task) }, onDelete: { onDelete(task) })
                .overlay(alignment: .bottom) {
                    Divider().padding(.leading, 42)
                }
        }
    }
}
