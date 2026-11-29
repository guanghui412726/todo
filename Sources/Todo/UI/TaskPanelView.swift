import SwiftData
import SwiftUI

struct TaskPanelView: View {
    let store: TaskStore
    var launchAtLogin = LaunchAtLoginService()
    var shortcutStatus: GlobalShortcutService.State = .stopped
    var onActiveCountChange: (Int) -> Void = { _ in }
    @Query private var tasks: [TaskItem]
    @AppStorage("launchAtLogin") private var isLaunchAtLoginEnabled = false
    @State private var saveFailed = false
    @State private var showsSettings = false
    @State private var launchAtLoginMessage: String?

    var body: some View {
        let active = TaskStore.sortedActive(tasks.filter { !$0.isCompleted })
        let completed = TaskStore.sortedCompleted(tasks.filter(\.isCompleted))
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                header(activeCount: active.count)
                if showsSettings {
                    SettingsView(isLaunchAtLoginEnabled: isLaunchAtLoginEnabled,
                                 launchAtLoginMessage: launchAtLoginMessage,
                                 shortcutStatus: shortcutStatus,
                                 onChange: changeLaunchAtLogin)
                }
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
        .onReceive(NotificationCenter.default.publisher(for: .clearTaskInputFocus)) { _ in
            showsSettings = false
        }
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
            Button {
                if !showsSettings { refreshLaunchAtLogin() }
                showsSettings.toggle()
            } label: {
                Image(systemName: "gearshape").frame(width: 24, height: 24)
            }
            .buttonStyle(.borderless)
            .fixedSize()
            .accessibilityLabel("设置")
            .accessibilityValue(showsSettings ? "已展开" : "已收起")
            .help("设置")
        }
    }

    private func refreshLaunchAtLogin() {
        let status = launchAtLogin.status
        isLaunchAtLoginEnabled = status == .enabled
        launchAtLoginMessage = status == .requiresApproval ? LaunchAtLoginService.approvalMessage : nil
    }

    private func changeLaunchAtLogin(_ enabled: Bool) {
        switch launchAtLogin.setEnabled(enabled) {
        case .success(let status):
            isLaunchAtLoginEnabled = status == .enabled
            launchAtLoginMessage = nil
        case .failure(let error):
            isLaunchAtLoginEnabled = error.status == .enabled
            launchAtLoginMessage = error.localizedDescription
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
