import XCTest
import ServiceManagement
@testable import JotDown

private final class FakeLoginItem: LoginItemService {
    var status: SMAppService.Status = .notRegistered
    var statusAfterRegister: SMAppService.Status = .enabled
    var error: Error?
    private(set) var registerCalls = 0
    private(set) var unregisterCalls = 0

    func register() throws {
        registerCalls += 1
        if let error { throw error }
        status = statusAfterRegister
    }

    func unregister() throws {
        unregisterCalls += 1
        if let error { throw error }
        status = .notRegistered
    }
}

@MainActor
final class LaunchAtLoginTests: XCTestCase {
    private var item: FakeLoginItem!

    override func setUp() async throws {
        item = FakeLoginItem()
    }

    func testReadingTheStatusChangesNothing() {
        item.status = .requiresApproval
        let manager = LaunchAtLoginManager(service: item)

        XCTAssertTrue(manager.requiresApproval)
        XCTAssertFalse(manager.isEnabled)
        XCTAssertEqual(item.registerCalls + item.unregisterCalls, 0)
    }

    func testEnableAndDisable() {
        let manager = LaunchAtLoginManager(service: item)

        manager.setEnabled(true)
        XCTAssertTrue(manager.isEnabled)

        manager.setEnabled(false)
        XCTAssertFalse(manager.isEnabled)
        XCTAssertEqual(item.registerCalls, 1)
        XCTAssertEqual(item.unregisterCalls, 1)
    }

    func testFailureLeavesTheToggleOff() {
        item.error = NSError(domain: "test", code: 1)
        let manager = LaunchAtLoginManager(service: item)

        manager.setEnabled(true)

        XCTAssertFalse(manager.isEnabled)
    }

    func testRequiresApprovalAfterRegistering() {
        item.statusAfterRegister = .requiresApproval
        let manager = LaunchAtLoginManager(service: item)

        manager.setEnabled(true)

        XCTAssertTrue(manager.requiresApproval)
    }

    func testRefreshPicksUpOutsideChanges() {
        let manager = LaunchAtLoginManager(service: item)
        item.status = .enabled

        manager.refresh()

        XCTAssertTrue(manager.isEnabled)
    }
}
