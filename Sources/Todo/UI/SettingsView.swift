import SwiftUI

struct SettingsView: View {
    let isLaunchAtLoginEnabled: Bool
    var launchAtLoginMessage: String? = nil
    var shortcutStatus: GlobalShortcutService.State = .stopped
    let onChange: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("登录时启动", isOn: Binding(get: { isLaunchAtLoginEnabled }, set: onChange))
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
            if shortcutStatus == .unavailable {
                Text("可从菜单栏打开")
                    .font(TaskTheme.secondaryFont)
                    .foregroundStyle(.secondary)
            }
        }
        .font(TaskTheme.primaryFont)
        .padding(12)
        .background(.quaternary.opacity(0.35), in: .rect(cornerRadius: 8))
    }
}
