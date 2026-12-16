import XCTest
import Combine
@testable import JotDown

@MainActor
final class SettingsStoreTests: XCTestCase {
    private var store: TestStore!

    override func setUp() async throws {
        store = TestStore()
    }

    override func tearDown() async throws {
        store.remove()
    }

    func testDefaults() {
        let settings = store.settings
        XCTAssertEqual(settings.noteText, "")
        XCTAssertFalse(settings.monospaced)
        XCTAssertEqual(settings.fontSize, 15)
        XCTAssertFalse(settings.isWindowTranslucent)
        XCTAssertFalse(settings.isPopupTranslucent)
        XCTAssertEqual(settings.defaultDestinationID, "")
        XCTAssertFalse(store.notesSettings.isShortcutVerified)
        XCTAssertFalse(store.notesSettings.useShortcutToSave)
    }

    func testValuesPersist() {
        store.settings.noteText = "draft"
        store.settings.fontSize = 22

        let reloaded = SettingsStore(defaults: store.defaults)

        XCTAssertEqual(reloaded.noteText, "draft")
        XCTAssertEqual(reloaded.fontSize, 22)
        XCTAssertEqual(store.defaults.string(forKey: AppConstants.Keys.quickPadDraft), "draft")
    }

    func testChangesArePublished() {
        var changes = 0
        let subscription = store.settings.objectWillChange.sink { changes += 1 }
        store.settings.noteText = "x"
        XCTAssertGreaterThan(changes, 0)
        subscription.cancel()
    }

    func testUnverifyingTurnsOffTheShortcut() {
        store.notesSettings.isShortcutVerified = true
        store.notesSettings.useShortcutToSave = true

        store.notesSettings.isShortcutVerified = false

        XCTAssertFalse(store.notesSettings.useShortcutToSave)
    }

    /// Keys written by earlier versions of the app
    func testValuesFromEarlierVersionsAreRead() {
        store.defaults.set("old draft", forKey: "QuickPadDraft")
        store.defaults.set(true, forKey: "shortcutVerified")
        store.defaults.set(true, forKey: "useShortcutToSave")

        XCTAssertEqual(SettingsStore(defaults: store.defaults).noteText, "old draft")
        let notesSettings = AppleNotesSettings(defaults: store.defaults)
        XCTAssertTrue(notesSettings.isShortcutVerified)
        XCTAssertTrue(notesSettings.useShortcutToSave)
    }

    func testTestsDoNotUseTheRealDefaults() {
        XCTAssertTrue(AppEnvironment.isTesting)
        XCTAssertNotEqual(AppEnvironment.defaults, UserDefaults.standard)
        XCTAssertEqual(AppEnvironment.windowAutosaveName, "JotDownWindowTests")
    }
}
