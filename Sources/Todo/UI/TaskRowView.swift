import SwiftUI

struct TaskRowView: View {
    let task: TaskItem
    let onToggle: () -> Void
    let onDelete: () -> Void
    @State private var isHovering = false

    private var completed: Bool { TaskPresentation.visualState(for: task) == .completed }

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onToggle) {
                Image(systemName: completed ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(completed ? TaskTheme.completedGreen : TaskTheme.sage)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(completed ? "撤销完成" : "完成任务")，\(task.title)")
            .accessibilityValue(completed ? "已完成" : "未完成")
            .accessibilityHint("点击切换完成状态")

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
                            let color = completed ? TaskTheme.completedGreen : (deadline.isOverdue ? Color.red : Color.secondary)
                            Text(deadline.text)
                                .font(TaskTheme.secondaryFont)
                                .foregroundStyle(color)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(color.opacity(0.11), in: Capsule())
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
            .foregroundStyle(isHovering ? Color.red.opacity(0.85) : Color.secondary)
            .accessibilityLabel("删除任务，\(task.title)")
            .help("删除任务")
        }
        .padding(.horizontal, 16)
        .frame(height: TaskTheme.rowHeight)
        .background(completed ? TaskTheme.completedGreen.opacity(0.045) : (isHovering ? Color.primary.opacity(0.035) : .clear))
        .onHover { isHovering = $0 }
    }
}
