import XCTest
@testable import JotDown

@MainActor
final class AppleNotesSettingsTests: XCTestCase {
    private var store: TestStore!

    override func setUp() async throws {
        store = TestStore()
    }

    override func tearDown() async throws {
        store.remove()
    }

    private var settings: AppleNotesSettings { store.notesSettings }

    // MARK: - Method
    func testMethodDefaultsToAppleScript() {
        XCTAssertEqual(settings.method, .appleScript)
        XCTAssertFalse(settings.useShortcutToSave)
    }

    func testMethodIsStoredInTheExistingShortcutSetting() {
        settings.method = .shortcut
        XCTAssertTrue(settings.useShortcutToSave)

        settings.method = .appleScript
        XCTAssertFalse(settings.useShortcutToSave)
    }

    func testMethodSurvivesANewInstance() {
        settings.method = .shortcut

        XCTAssertEqual(AppleNotesSettings(defaults: store.defaults).method, .shortcut)
    }

    func testMethodTitles() {
        XCTAssertEqual(AppleNotesMethod.allCases.map(\.title), ["AppleScript", "Shortcuts"])
        XCTAssertEqual(AppleNotesMethod.allCases.map(\.rawValue), ["appleScript", "shortcut"])
    }

    func testLosingVerificationReturnsToAppleScript() {
        settings.isShortcutVerified = true
        settings.method = .shortcut

        settings.isShortcutVerified = false

        XCTAssertEqual(settings.method, .appleScript)
    }

    // MARK: - Remembered permission
    func testNothingIsKnownAtFirst() {
        for target in AutomationTarget.allCases {
            XCTAssertEqual(settings.permission(for: target), .unknown)
        }
    }

    func testAllowedAndDeniedAreRemembered() {
        settings.record(.allowed, for: .notes)
        settings.record(.denied, for: .shortcutsEvents)

        XCTAssertEqual(settings.permission(for: .notes), .allowed)
        XCTAssertEqual(settings.permission(for: .shortcutsEvents), .denied)
    }

    func testTargetsAreRememberedSeparately() {
        settings.record(.denied, for: .notes)

        XCTAssertEqual(settings.permission(for: .shortcutsEvents), .unknown)
    }

    func testAnAnswerReplacesTheOneBefore() {
        settings.record(.denied, for: .notes)
        settings.record(.allowed, for: .notes)
        XCTAssertEqual(settings.permission(for: .notes), .allowed)

        settings.record(.denied, for: .notes)
        XCTAssertEqual(settings.permission(for: .notes), .denied)
    }

    func testNoAnswerKeepsWhatWasKnown() {
        settings.record(.denied, for: .notes)

        settings.record(.notDetermined, for: .notes)
        settings.record(.targetNotRunning, for: .notes)

        XCTAssertEqual(settings.permission(for: .notes), .denied)
    }

    func testNoAnswerLeavesUnknownUnknown() {
        settings.record(.targetNotRunning, for: .shortcutsEvents)
        settings.record(.notDetermined, for: .shortcutsEvents)

        XCTAssertEqual(settings.permission(for: .shortcutsEvents), .unknown)
    }

    func testPermissionsSurviveANewInstance() {
        settings.record(.allowed, for: .notes)
        settings.record(.denied, for: .shortcutsEvents)

        let other = AppleNotesSettings(defaults: store.defaults)

        XCTAssertEqual(other.permission(for: .notes), .allowed)
        XCTAssertEqual(other.permission(for: .shortcutsEvents), .denied)
    }

    func testAnUnreadableStoredValueIsUnknown() {
        store.defaults.set("nonsense", forKey: AppConstants.Keys.notesPermission)

        XCTAssertEqual(AppleNotesSettings(defaults: store.defaults).permission(for: .notes), .unknown)
    }

    func testTargetsKnowTheirApps() {
        XCTAssertEqual(AutomationTarget.notes.bundleID, "com.apple.Notes")
        XCTAssertEqual(AutomationTarget.shortcutsEvents.bundleID, "com.apple.shortcuts.events")
        XCTAssertEqual(AutomationTarget.notes.appName, "Notes")
        XCTAssertEqual(AutomationTarget.shortcutsEvents.appName, "Shortcuts Events")
        XCTAssertEqual(AppleNotesDestination.notesBundleID, AutomationTarget.notes.bundleID)
    }

    // MARK: - After a check
    func testACheckFindingNotAskedClearsAnAllowedAnswer() {
        settings.record(.allowed, for: .notes)

        settings.record(.notDetermined, for: .notes, afterCheck: true)

        XCTAssertEqual(settings.permission(for: .notes), .unknown)
    }

    func testACheckFindingNotAskedClearsADeniedAnswerToo() {
        settings.record(.denied, for: .shortcutsEvents)

        settings.record(.notDetermined, for: .shortcutsEvents, afterCheck: true)

        XCTAssertEqual(settings.permission(for: .shortcutsEvents), .unknown)
    }

    func testACheckWhichCouldNotAskKeepsTheAnswer() {
        settings.record(.denied, for: .notes)

        settings.record(.targetNotRunning, for: .notes, afterCheck: true)

        XCTAssertEqual(settings.permission(for: .notes), .denied)
    }

    func testACheckStillRemembersAllowedAndDenied() {
        settings.record(.allowed, for: .notes, afterCheck: true)
        settings.record(.denied, for: .shortcutsEvents, afterCheck: true)

        XCTAssertEqual(settings.permission(for: .notes), .allowed)
        XCTAssertEqual(settings.permission(for: .shortcutsEvents), .denied)
    }

    func testRememberedPermissionRulesForAChange() {
        XCTAssertEqual(RememberedPermission.allowed.checked(by: .notDetermined), .unknown)
        XCTAssertEqual(RememberedPermission.allowed.checked(by: .targetNotRunning), .allowed)
        XCTAssertEqual(RememberedPermission.unknown.checked(by: .allowed), .allowed)
        XCTAssertEqual(RememberedPermission.allowed.checked(by: .denied), .denied)
        XCTAssertEqual(RememberedPermission.allowed.updated(by: .notDetermined), .allowed, "A plain answer never clears")
    }
}
