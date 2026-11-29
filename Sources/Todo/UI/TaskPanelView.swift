import SwiftData
import SwiftUI

struct TaskPanelView: View {
    let store: TaskStore
    var onActiveCountChange: (Int) -> Void = { _ in }
    @Query private var tasks: [TaskItem]
    @State private var saveFailed = false

    var body: some View {
        let active = TaskStore.sortedActive(tasks.filter { !$0.isCompleted })
        let completed = TaskStore.sortedCompleted(tasks.filter(\.isCompleted))
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                header(activeCount: active.count)
                TaskComposerView { title, dueAt in
                    save { try store.add(title: title, dueAt: dueAt) }
                }
                if saveFailed {
                    Label("保存失败，请重试。", systemImage: "exclamationmark.circle")
                        .font(TaskTheme.secondaryFont)
                        .foregroundStyle(.red)
                }
            }
            .padding(16)
            Divider()
            TaskListView(activeTasks: active, completedTasks: completed,
                         onToggle: { task in save { try store.toggleCompletion(task) } },
                         onDelete: { task in save { try store.delete(task) } })
        }
        .frame(width: TaskTheme.panelWidth)
        .tint(TaskTheme.sage)
        .onChange(of: active.count, initial: true) { _, count in onActiveCountChange(count) }
    }

    private func header(activeCount: Int) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("任务清单")
                    .font(.title3.weight(.semibold))
                TimelineView(.everyMinute) { timeline in
                    let date = timeline.date.formatted(.dateTime.month().day().weekday().locale(Locale(identifier: "zh_CN")))
                    Text("\(date) · \(activeCount) 项待办")
                        .font(TaskTheme.secondaryFont)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Menu {
                Text("打开面板：⌘ ⇧ Space")
                    .accessibilityLabel("打开面板快捷键，Command Shift 空格")
            } label: {
                Image(systemName: "gearshape").frame(width: 24, height: 24)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("设置")
            .help("设置")
        }
    }

    @discardableResult
    private func save(_ action: () throws -> Void) -> Bool {
        do {
            try action()
            saveFailed = false
            return true
        } catch {
            saveFailed = true
            return false
        }
    }
}
