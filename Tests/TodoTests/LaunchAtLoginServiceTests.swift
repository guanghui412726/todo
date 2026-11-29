import Carbon
import ServiceManagement
import SwiftUI
import Vision
import XCTest
@testable import Todo

final class LaunchAtLoginServiceTests: XCTestCase {
    @MainActor
    func testEnablingRegistersTheLoginItem() throws {
        let service = LaunchAtLoginService(client: FakeLaunchAtLoginClient(status: .notRegistered))

        XCTAssertEqual(try service.setEnabled(true).get(), .enabled)
        XCTAssertEqual(service.status, .enabled)
    }

    @MainActor
    func testDisablingUnregistersTheLoginItem() throws {
        let service = LaunchAtLoginService(client: FakeLaunchAtLoginClient(status: .enabled))

        XCTAssertEqual(try service.setEnabled(false).get(), .notRegistered)
        XCTAssertEqual(service.status, .notRegistered)
    }

    @MainActor
    func testFailedRegistrationReturnsTheStatusReadAfterTheError() {
        let client = FakeLaunchAtLoginClient(status: .notRegistered)
        client.registrationStatus = .requiresApproval
        client.changeError = FakeLaunchAtLoginClient.ChangeError.denied
        let service = LaunchAtLoginService(client: client)

        guard case .failure(let error) = service.setEnabled(true) else {
            return XCTFail("Expected registration to fail")
        }

        XCTAssertEqual(error.status, .requiresApproval)
        XCTAssertNotNil(error.errorDescription)
    }

    @MainActor
    func testFailedUnregistrationReturnsEnabledForToggleRollback() {
        let client = FakeLaunchAtLoginClient(status: .enabled)
        client.unregistrationStatus = .enabled
        client.changeError = FakeLaunchAtLoginClient.ChangeError.denied
        let service = LaunchAtLoginService(client: client)

        guard case .failure(let error) = service.setEnabled(false) else {
            return XCTFail("Expected unregistration to fail")
        }

        XCTAssertEqual(error.status, .enabled)
        XCTAssertNotNil(error.errorDescription)
    }

    @MainActor
    func testRegistrationRequiringApprovalDoesNotReportAnEnabledLoginItem() {
        let client = FakeLaunchAtLoginClient(status: .notRegistered)
        client.registrationStatus = .requiresApproval
        let service = LaunchAtLoginService(client: client)

        guard case .failure(let error) = service.setEnabled(true) else {
            return XCTFail("Expected the login item to require approval")
        }

        XCTAssertEqual(error.status, .requiresApproval)
        XCTAssertNotNil(error.errorDescription)
    }

    @MainActor
    func testUnchangedRequestsSucceedWithoutMutatingTheLoginItem() throws {
        let client = FakeLaunchAtLoginClient(status: .enabled)
        client.changeError = FakeLaunchAtLoginClient.ChangeError.denied
        let service = LaunchAtLoginService(client: client)

        XCTAssertEqual(try service.setEnabled(true).get(), .enabled)
        client.status = .notRegistered
        XCTAssertEqual(try service.setEnabled(false).get(), .notRegistered)
        XCTAssertEqual(client.changeCount, 0)
    }

    @MainActor
    func testSettingsShowSeparateUnavailableStatusAndMenuBarFallback() {
        let settings = SettingsView(isLaunchAtLoginEnabled: false, shortcutStatus: .unavailable, onChange: { _ in })
        XCTAssertEqual(settings.shortcutStatusMessages, ["快捷键不可用", "可从菜单栏打开"])
        let available = SettingsView(isLaunchAtLoginEnabled: false, shortcutStatus: .registered, onChange: { _ in })
        XCTAssertTrue(available.shortcutStatusMessages.isEmpty)
    }

    @MainActor
    func testSettingsRenderExactMenuBarFallbackWhenShortcutRegistrationFails() throws {
        let shortcut = GlobalShortcutService(registerHotKey: { _, _, _ in
            OSStatus(eventHotKeyExistsErr)
        })
        let status = shortcut.start(handler: { XCTFail("An unavailable shortcut must not fire") })
        let settings = SettingsView(isLaunchAtLoginEnabled: false, shortcutStatus: status, onChange: { _ in })
        let renderer = ImageRenderer(content: settings
            .frame(width: 348)
            .background(.white)
            .environment(\.colorScheme, .light))
        renderer.scale = 4
        let image = try XCTUnwrap(renderer.cgImage)
        let request = VNRecognizeTextRequest()
        request.recognitionLanguages = ["zh-Hans", "en-US"]
        try VNImageRequestHandler(cgImage: image).perform([request])

        let lines = request.results?.compactMap { $0.topCandidates(1).first?.string } ?? []
        XCTAssertTrue(lines.contains("可从菜单栏打开"), "Rendered text: \(lines)")
    }
}

@MainActor
private final class FakeLaunchAtLoginClient: LaunchAtLoginClient {
    enum ChangeError: Error { case denied }

    var status: SMAppService.Status
    var registrationStatus: SMAppService.Status = .enabled
    var unregistrationStatus: SMAppService.Status = .notRegistered
    var changeError: ChangeError?
    private(set) var changeCount = 0

    init(status: SMAppService.Status) {
        self.status = status
    }

    func register() throws {
        changeCount += 1
        status = registrationStatus
        if let changeError { throw changeError }
    }

    func unregister() throws {
        changeCount += 1
        status = unregistrationStatus
        if let changeError { throw changeError }
    }
}
