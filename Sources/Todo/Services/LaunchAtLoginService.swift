import Foundation
import ServiceManagement

@MainActor
protocol LaunchAtLoginClient {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() throws
}

private struct MainAppLaunchAtLoginClient: LaunchAtLoginClient {
    var status: SMAppService.Status { SMAppService.mainApp.status }

    func register() throws {
        try SMAppService.mainApp.register()
    }

    func unregister() throws {
        try SMAppService.mainApp.unregister()
    }
}

@MainActor
struct LaunchAtLoginService {
    nonisolated static let approvalMessage = "请在系统设置的“登录项”中允许 Todo 登录时启动。"

    struct ChangeError: LocalizedError {
        let status: SMAppService.Status
        let underlyingError: (any Error)?

        var errorDescription: String? {
            if status == .requiresApproval { return LaunchAtLoginService.approvalMessage }
            if let underlyingError {
                return "无法更改登录启动设置。\(underlyingError.localizedDescription)"
            }
            return "登录启动状态未更新，请重试。"
        }
    }

    private let client: any LaunchAtLoginClient

    init() {
        self.init(client: MainAppLaunchAtLoginClient())
    }

    init(client: any LaunchAtLoginClient) {
        self.client = client
    }

    var status: SMAppService.Status { client.status }

    func setEnabled(_ enabled: Bool) -> Result<SMAppService.Status, ChangeError> {
        let previousStatus = status
        if matches(previousStatus, enabled: enabled) { return .success(previousStatus) }
        if enabled && previousStatus == .requiresApproval {
            return .failure(ChangeError(status: previousStatus, underlyingError: nil))
        }

        do {
            if enabled {
                try client.register()
            } else {
                try client.unregister()
            }
        } catch {
            return .failure(ChangeError(status: status, underlyingError: error))
        }

        let updatedStatus = status
        if matches(updatedStatus, enabled: enabled) { return .success(updatedStatus) }
        return .failure(ChangeError(status: updatedStatus, underlyingError: nil))
    }

    private func matches(_ status: SMAppService.Status, enabled: Bool) -> Bool {
        enabled ? status == .enabled : status == .notRegistered || status == .notFound
    }
}
