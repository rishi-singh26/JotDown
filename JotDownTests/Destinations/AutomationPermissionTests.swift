import XCTest
@testable import JotDown

final class AutomationPermissionTests: XCTestCase {
    func testStatusCodes() {
        XCTAssertEqual(SystemAutomationPermission.map(0), .allowed)
        XCTAssertEqual(SystemAutomationPermission.map(-1743), .denied)
        XCTAssertEqual(SystemAutomationPermission.map(-1744), .notDetermined)
        XCTAssertEqual(SystemAutomationPermission.map(-600), .targetNotRunning)
        XCTAssertEqual(SystemAutomationPermission.map(-1), .notDetermined)
    }
}
