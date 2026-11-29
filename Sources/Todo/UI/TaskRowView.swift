import SwiftUI

struct TaskRowView: View {
    let task: TaskItem
    let onToggle: () -> Void
    let onDelete: () -> Void

    private var completed: Bool { TaskPresentation.visualState(for: task) == .completed }

    var body: some View {
        HStack(spacing: 10) {
            Toggle(isOn: Binding(get: { task.isCompleted }, set: { _ in onToggle() })) {
                Text(task.title)
            }
            .toggleStyle(.checkbox)
            .labelsHidden()
            .tint(TaskTheme.sage)
            .accessibilityLabel("\(completed ? "撤销完成" : "完成任务")，\(task.title)")

            VStack(alignment: .leading, spacing: 3) {
                Text(task.title)
                    .font(TaskTheme.primaryFont)
                    .foregroundStyle(completed ? TaskTheme.sage : Color.primary)
                    .strikethrough(completed)
                    .lineLimit(task.dueAt == nil ? 2 : 1)
                    .help(task.title)
                if task.dueAt != nil {
                    TimelineView(.everyMinute) { timeline in
                        if let deadline = TaskPresentation.deadline(for: task, now: timeline.date, calendar: .current) {
                            let color = completed ? TaskTheme.sage : (deadline.isOverdue ? Color.red : Color.secondary)
                            Text(deadline.text)
                                .font(TaskTheme.secondaryFont)
                                .foregroundStyle(color)
                                .accessibilityLabel("\(deadline.isOverdue ? "已逾期" : "截止时间")，\(deadline.text)")
                        }
                    }
                }
            }

            Spacer(minLength: 4)
            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash")
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .accessibilityLabel("删除任务，\(task.title)")
            .help("删除任务")
        }
        .padding(.horizontal, 16)
        .frame(height: TaskTheme.rowHeight)
    }
}
