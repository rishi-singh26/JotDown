import XCTest
import Combine
@testable import JotDown

@MainActor
final class AppControllerTests: XCTestCase {
    private var store: TestStore!

    override func setUp() async throws {
        store = TestStore()
    }

    override func tearDown() async throws {
        store.remove()
    }

    func testDefaults() {
        let controller = store.controller
        XCTAssertEqual(controller.noteText, "")
        XCTAssertFalse(controller.monospaced)
        XCTAssertEqual(controller.fontSize, 15)
        XCTAssertFalse(controller.isWindowTranslucent)
        XCTAssertFalse(controller.isPopupTranslucent)
        XCTAssertFalse(controller.isShortcutVerified)
        XCTAssertFalse(controller.useShortcutToSave)
    }

    func testValuesPersist() {
        store.controller.noteText = "draft"
        store.controller.fontSize = 22

        let reloaded = AppController(defaults: store.defaults)

        XCTAssertEqual(reloaded.noteText, "draft")
        XCTAssertEqual(reloaded.fontSize, 22)
        XCTAssertEqual(store.defaults.string(forKey: AppConstants.Keys.quickPadDraft), "draft")
    }

    func testChangesArePublished() {
        var changes = 0
        let subscription = store.controller.objectWillChange.sink { changes += 1 }
        store.controller.noteText = "x"
        XCTAssertGreaterThan(changes, 0)
        subscription.cancel()
    }

    func testUnverifyingTurnsOffTheShortcut() {
        store.controller.isShortcutVerified = true
        store.controller.useShortcutToSave = true

        store.controller.isShortcutVerified = false

        XCTAssertFalse(store.controller.useShortcutToSave)
    }

    func testTestsDoNotUseTheRealDefaults() {
        XCTAssertTrue(AppEnvironment.isTesting)
        XCTAssertNotEqual(AppEnvironment.defaults, UserDefaults.standard)
        XCTAssertEqual(AppEnvironment.windowAutosaveName, "JotDownWindowTests")
    }
}
