import XCTest
@testable import Todo

final class AppSmokeTests: XCTestCase {
    func testPackageModuleLoads() {
        XCTAssertTrue(TodoApp.appName == "Todo")
    }
}
