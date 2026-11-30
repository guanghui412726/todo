import Accessibility
import SwiftData
import SwiftUI

@MainActor
enum TaskPanelMutation {
    case add(TaskComposerDraft)
    case toggle(TaskItem)
    case delete(TaskItem)

    var canRetry: Bool {
        switch self {
        case let .add(draft): return !draft.trimmedTitle.isEmpty
        case let .toggle(task), let .delete(task): return task.modelContext != nil && !task.isDeleted
        }
    }

    var failureMessage: String {
        switch self {
        case .add: return "无法添加任务"
        case let .toggle(task): return canRetry ? "无法更改“\(task.title)”的完成状态" : "该任务已删除"
        case let .delete(task): return canRetry ? "无法删除“\(task.title)”" : "该任务已删除"
        }
    }

    fileprivate func matches(_ other: Self) -> Bool {
        switch (self, other) {
        case let (.add(left), .add(right)):
            return left === right
        case let (.toggle(left), .toggle(right)), let (.delete(left), .delete(right)):
            return left === right || left.persistentModelID == right.persistentModelID
        default:
            return false
        }
    }

    func perform(in store: TaskStore) throws {
        switch self {
        case let .add(draft): try draft.save(in: store)
        case let .toggle(task): try store.toggleCompletion(task)
        case let .delete(task): try store.delete(task)
        }
    }
}

@MainActor
struct TaskPanelSaves {
    private var failures: [TaskPanelMutation] = []
    var pendingFailure: TaskPanelMutation? { failures.first }

    mutating func dismissPendingFailure() {
        if !failures.isEmpty { failures.removeFirst() }
    }

    mutating func perform(_ mutation: TaskPanelMutation, in store: TaskStore) throws {
        do {
            try mutation.perform(in: store)
            failures.removeAll { $0.matches(mutation) }
        } catch {
            if !failures.contains(where: { $0.matches(mutation) }) {
                failures.append(mutation)
            }
            throw error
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
    @State private var saves = TaskPanelSaves()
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
                if let failure = saves.pendingFailure { errorBanner(for: failure) }
            }
            .padding(16)
            .layoutPriority(1)
            Divider()
            TaskListView(activeTasks: active, completedTasks: completed,
                         onToggle: { save(.toggle($0)) },
                         onDelete: { save(.delete($0)) })
        }
        .frame(width: TaskTheme.panelWidth)
        .frame(maxHeight: TaskTheme.panelMaxHeight)
        .background(TaskTheme.panelBackground)
        .clipShape(RoundedRectangle(cornerRadius: TaskTheme.panelCornerRadius, style: .continuous))
        .tint(TaskTheme.sage)
        .onExitCommand(perform: onClose)
        .onChange(of: active.count, initial: true) { _, count in onActiveCountChange(count) }
        .onReceive(NotificationCenter.default.publisher(for: .clearTaskInputFocus)) { _ in
            showsSettings = false
        }
    }

    private func header(activeCount: Int) -> some View {
        HStack {
            HStack(spacing: 10) {
                Image(nsImage: TaskBeanIconRenderer.makeTemplateImage())
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 24, height: 22)
                    .foregroundStyle(TaskTheme.sage)
                    .accessibilityHidden(true)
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
            }
            Spacer()
            Button {
                if !showsSettings { refreshLaunchAtLogin() }
                showsSettings.toggle()
            } label: {
                Image(systemName: "gearshape").frame(width: 24, height: 24)
            }
            .buttonStyle(.borderless)
            .background(Color.primary.opacity(0.06), in: Circle())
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
            Label(mutation.failureMessage, systemImage: "exclamationmark.circle")
                .foregroundStyle(.red)
                .lineLimit(2)
            Spacer()
            Button("重试") {
                save(mutation)
                if saves.pendingFailure == nil { focusComposer() }
            }
            .disabled(!mutation.canRetry)
            .accessibilityLabel("重试保存任务")
            Button("关闭") {
                saves.dismissPendingFailure()
                focusComposer()
            }
            .accessibilityLabel("关闭保存错误提示")
        }
        .controlSize(.small)
        .font(TaskTheme.secondaryFont)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func focusComposer() {
        NotificationCenter.default.post(name: .focusTaskInput, object: nil)
    }

    private func save(_ mutation: TaskPanelMutation) {
        do {
            try saves.perform(mutation, in: store)
        } catch {
            AccessibilityNotification.Announcement(mutation.failureMessage).post()
        }
    }
}
