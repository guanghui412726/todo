import Carbon
import XCTest
@testable import Todo

final class AppShellTests: XCTestCase {
    func testOpenShowsPopover() {
        var state = PopoverPresentationState()

        state.open()

        XCTAssertTrue(state.isOpen)
    }

    func testCloseHidesPopover() {
        var state = PopoverPresentationState()
        state.open()

        state.close()

        XCTAssertFalse(state.isOpen)
    }

    func testToggleAlternatesBetweenClosedAndOpen() {
        var state = PopoverPresentationState()

        XCTAssertFalse(state.isOpen)
        state.toggle()
        XCTAssertTrue(state.isOpen)
        state.toggle()
        XCTAssertFalse(state.isOpen)
    }

    @MainActor
    func testShortcutRegistrationFailureReturnsUnavailable() {
        let shortcut = GlobalShortcutService(registerHotKey: { _, _, _ in
            OSStatus(eventHotKeyExistsErr)
        })

        let result = shortcut.start(handler: { XCTFail("An unavailable shortcut must not fire") })

        XCTAssertEqual(result, .unavailable)
        XCTAssertEqual(shortcut.state, .unavailable)
        XCTAssertFalse(shortcut.isRegistered)
    }
}
