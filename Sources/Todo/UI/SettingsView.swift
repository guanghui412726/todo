import SwiftUI

struct SettingsView: View {
    let isLaunchAtLoginEnabled: Bool
    var launchAtLoginMessage: String? = nil
    var shortcutStatus: GlobalShortcutService.State = .stopped
    let onChange: @MainActor @Sendable (Bool) -> Void

    var shortcutStatusMessages: [String] {
        shortcutStatus == .unavailable ? ["快捷键不可用", "可从菜单栏打开"] : []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("登录时启动", isOn: Binding(get: { isLaunchAtLoginEnabled }, set: { onChange($0) }))
                .toggleStyle(.switch)
            if let launchAtLoginMessage {
                Label(launchAtLoginMessage, systemImage: "exclamationmark.circle")
                    .font(TaskTheme.secondaryFont)
                    .foregroundStyle(.secondary)
            }
            LabeledContent("打开面板快捷键") {
                Text("⌘ ⇧ Space")
                    .accessibilityLabel("Command Shift 空格")
            }
            ForEach(shortcutStatusMessages, id: \.self) { message in
                Text(message)
                    .font(TaskTheme.secondaryFont)
                    .foregroundStyle(.secondary)
            }
        }
        .font(TaskTheme.primaryFont)
        .padding(12)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(TaskTheme.softBorder, lineWidth: 1)
        }
    }
}
