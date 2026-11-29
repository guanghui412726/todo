import Accessibility
import SwiftData
import SwiftUI

@MainActor
enum TaskPanelMutation {
    case add(TaskComposerDraft)
    case toggle(TaskItem)
    case delete(TaskItem)

    var canRetry: Bool {
        if case let .add(draft) = self { return !draft.trimmedTitle.isEmpty }
        return true
    }

    func perform(in store: TaskStore) throws {
        switch self {
        case let .add(draft): try draft.save(in: store)
        case let .toggle(task): try store.toggleCompletion(task)
        case let .delete(task): try store.delete(task)
        }
    }
}

struct TaskPanelView: View {
    let store: TaskStore
    var launchAtLogin = LaunchAtLoginService()
    var shortcutStatus: GlobalShortcutService.State = .stopped
    var onClose: () -> Void = {}
    var onActiveCountChange: (Int) -> Void = { _ in }
    @Query private var tasks: [TaskItem]
    @AppStorage("launchAtLogin") private var isLaunchAtLoginEnabled = false
    @State private var failedMutation: TaskPanelMutation?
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
                TaskComposerView { save(.add($0)) }
                if let failedMutation { errorBanner(for: failedMutation) }
            }
            .padding(16)
            Divider()
            TaskListView(activeTasks: active, completedTasks: completed,
                         onToggle: { save(.toggle($0)) },
                         onDelete: { save(.delete($0)) })
        }
        .frame(width: TaskTheme.panelWidth)
        .tint(TaskTheme.sage)
        .onExitCommand(perform: onClose)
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

    private func errorBanner(for mutation: TaskPanelMutation) -> some View {
        HStack {
            Label("任务未保存", systemImage: "exclamationmark.circle")
                .foregroundStyle(.red)
            Spacer()
            Button("重试") {
                save(mutation)
                if failedMutation == nil { focusComposer() }
            }
            .disabled(!mutation.canRetry)
            .accessibilityLabel("重试保存任务")
            Button("关闭") {
                failedMutation = nil
                focusComposer()
            }
            .accessibilityLabel("关闭保存错误提示")
        }
        .controlSize(.small)
        .font(TaskTheme.secondaryFont)
    }

    private func focusComposer() {
        NotificationCenter.default.post(name: .focusTaskInput, object: nil)
    }

    private func save(_ mutation: TaskPanelMutation) {
        do {
            try mutation.perform(in: store)
            failedMutation = nil
        } catch {
            failedMutation = mutation
            AccessibilityNotification.Announcement("任务未保存，可重试。").post()
        }
    }
}
