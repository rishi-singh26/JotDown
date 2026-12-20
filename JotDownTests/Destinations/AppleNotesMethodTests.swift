import XCTest
import Combine
@testable import JotDown

/// Choosing between AppleScript and the shortcut, and what is said when one cannot be used
@MainActor
final class AppleNotesMethodTests: XCTestCase {
    private var store: TestStore!
    private var runner: FakeScriptRunner!
    private var destination: AppleNotesDestination!

    private var settings: AppleNotesSettings { store.notesSettings }
    private let appleScript = AppleNotesMethod.appleScript.rawValue
    private let shortcut = AppleNotesMethod.shortcut.rawValue

    override func setUp() async throws {
        store = TestStore()
        runner = FakeScriptRunner()
        destination = AppleNotesDestination(settings: store.notesSettings, runner: runner)
    }

    override func tearDown() async throws {
        store.remove()
    }

    private func error(saving text: String = "note") async -> DestinationError? {
        do {
            _ = try await destination.save(Note(text: text, monospaced: false))
            XCTFail("Expected an error")
            return nil
        } catch {
            return error as? DestinationError
        }
    }

    // MARK: - Methods
    func testOffersAppleScriptAndShortcuts() {
        XCTAssertEqual(destination.saveMethods, [
            SaveMethod(id: "appleScript", title: "AppleScript"),
            SaveMethod(id: "shortcut", title: "Shortcuts")
        ])
    }

    func testTheCurrentMethodFollowsTheSetting() {
        XCTAssertEqual(destination.currentSaveMethodID, appleScript)

        settings.method = .shortcut
        XCTAssertEqual(destination.currentSaveMethodID, shortcut)
    }

    func testSelectingAMethodChangesTheSetting() {
        destination.selectSaveMethod(id: shortcut)
        XCTAssertEqual(settings.method, .shortcut)

        destination.selectSaveMethod(id: appleScript)
        XCTAssertEqual(settings.method, .appleScript)
    }

    func testSelectingAnUnknownMethodChangesNothing() {
        settings.method = .shortcut

        destination.selectSaveMethod(id: "carrierPigeon")

        XCTAssertEqual(settings.method, .shortcut)
    }

    // MARK: - Readiness
    func testAppleScriptIsReadyUntilPermissionIsKnownToBeDenied() {
        XCTAssertNil(destination.readiness(ofMethod: appleScript))

        settings.record(.allowed, for: .notes)
        XCTAssertNil(destination.readiness(ofMethod: appleScript))

        settings.record(.denied, for: .notes)
        XCTAssertEqual(destination.readiness(ofMethod: appleScript), AppleNotesDestination.permissionRecovery(for: .notes))
    }

    func testAppleScriptDoesNotCareAboutShortcutsPermission() {
        settings.record(.denied, for: .shortcutsEvents)

        XCTAssertNil(destination.readiness(ofMethod: appleScript))
    }

    func testShortcutNeedsToBeSetUpFirst() {
        XCTAssertEqual(destination.readiness(ofMethod: shortcut), AppleNotesDestination.installRecovery)

        settings.isShortcutVerified = true
        XCTAssertNil(destination.readiness(ofMethod: shortcut))
    }

    func testShortcutNeedsPermissionOnceItIsSetUp() {
        settings.isShortcutVerified = true

        settings.record(.allowed, for: .shortcutsEvents)
        XCTAssertNil(destination.readiness(ofMethod: shortcut))

        settings.record(.denied, for: .shortcutsEvents)
        XCTAssertEqual(destination.readiness(ofMethod: shortcut), AppleNotesDestination.permissionRecovery(for: .shortcutsEvents))
    }

    func testAShortcutWhichIsNotSetUpIsReportedBeforeItsPermission() {
        settings.record(.denied, for: .shortcutsEvents)

        XCTAssertEqual(destination.readiness(ofMethod: shortcut), AppleNotesDestination.installRecovery)
    }

    func testShortcutDoesNotCareAboutNotesPermission() {
        settings.isShortcutVerified = true
        settings.record(.denied, for: .notes)

        XCTAssertNil(destination.readiness(ofMethod: shortcut))
    }

    func testReadinessOfAnUnknownMethodIsNotAProblem() {
        XCTAssertNil(destination.readiness(ofMethod: "carrierPigeon"))
    }

    func testReadinessRunsNothing() {
        _ = destination.readiness(ofMethod: appleScript)
        _ = destination.readiness(ofMethod: shortcut)

        XCTAssertTrue(runner.calls.isEmpty)
    }

    // MARK: - What the user is told
    func testPermissionProblemsNameTheAppAndPointAtItsRow() {
        let notes = AppleNotesDestination.permissionRecovery(for: .notes)
        let shortcuts = AppleNotesDestination.permissionRecovery(for: .shortcutsEvents)

        XCTAssertEqual(notes.title, "Allow JotDown to control Notes")
        XCTAssertEqual(shortcuts.title, "Allow JotDown to control Shortcuts")
        XCTAssertEqual(notes.statusText, "Allow Notes in Settings")
        XCTAssertEqual(shortcuts.statusText, "Allow Shortcuts in Settings")
        XCTAssertTrue(notes.message.contains("AppleScript"))
        XCTAssertTrue(shortcuts.message.contains("shortcut"))
        XCTAssertTrue(notes.message.contains("Settings › Permissions"))
        XCTAssertEqual(notes.focus, AutomationTarget.notes.rawValue)
        XCTAssertEqual(shortcuts.focus, AutomationTarget.shortcutsEvents.rawValue)
        XCTAssertNotEqual(notes.focus, shortcuts.focus)
    }

    func testAMissingShortcutPointsAtTheShortcutRow() {
        let recovery = AppleNotesDestination.installRecovery

        XCTAssertEqual(recovery.title, "The “JotDown Send to Notes” shortcut isn’t set up")
        XCTAssertEqual(recovery.statusText, "Set up the shortcut in Settings")
        XCTAssertEqual(recovery.focus, AppleNotesDestination.shortcutFocus)
        XCTAssertTrue(recovery.message.contains("verify"))
        XCTAssertNotEqual(recovery.focus, AutomationTarget.notes.rawValue)
        XCTAssertNotEqual(recovery.focus, AutomationTarget.shortcutsEvents.rawValue)
    }

    func testThePrivacySettingsLinkOpensAutomation() {
        XCTAssertEqual(
            AppleNotesDestination.automationSettingsURL,
            URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")
        )
    }

    // MARK: - Saving remembers what it learns
    func testSavingWithAppleScriptRemembersThatNotesIsAllowed() async throws {
        _ = try await destination.save(Note(text: "note", monospaced: false))

        XCTAssertEqual(settings.permission(for: .notes), .allowed)
        XCTAssertEqual(settings.permission(for: .shortcutsEvents), .unknown)
    }

    func testSavingWithTheShortcutRemembersThatShortcutsIsAllowed() async throws {
        settings.isShortcutVerified = true
        settings.method = .shortcut

        _ = try await destination.save(Note(text: "note", monospaced: false))

        XCTAssertEqual(settings.permission(for: .shortcutsEvents), .allowed)
        XCTAssertEqual(settings.permission(for: .notes), .unknown)
    }

    func testAppleScriptWithoutPermissionAsksForIt() async {
        runner.handler = { _ in throw ScriptError.permissionDenied }

        let error = await error()

        XCTAssertEqual(error, .actionRequired(AppleNotesDestination.permissionRecovery(for: .notes)))
        XCTAssertEqual(settings.permission(for: .notes), .denied)
        XCTAssertEqual(runner.calls.count, 1)
    }

    func testTheShortcutWithoutPermissionAsksForIt() async {
        settings.isShortcutVerified = true
        settings.method = .shortcut
        runner.handler = { _ in throw ScriptError.permissionDenied }

        let error = await error()

        XCTAssertEqual(error, .actionRequired(AppleNotesDestination.permissionRecovery(for: .shortcutsEvents)))
        XCTAssertEqual(settings.permission(for: .shortcutsEvents), .denied)
        XCTAssertEqual(settings.permission(for: .notes), .unknown)
        XCTAssertEqual(runner.calls.count, 1)
    }

    func testAMissingShortcutAsksToAddItAndForgetsVerification() async {
        settings.isShortcutVerified = true
        settings.method = .shortcut
        runner.handler = { _ in throw ScriptError.shortcutNotFound }

        let error = await error()

        XCTAssertEqual(error, .actionRequired(AppleNotesDestination.installRecovery))
        XCTAssertEqual(runner.calls.count, 1, "Saving another way would hide that the shortcut is gone")
        XCTAssertFalse(settings.isShortcutVerified)
        XCTAssertEqual(settings.method, .appleScript)
    }

    func testARecoveredPermissionIsRememberedAsAllowedAgain() async throws {
        settings.record(.denied, for: .notes)

        _ = try await destination.save(Note(text: "note", monospaced: false))

        XCTAssertEqual(settings.permission(for: .notes), .allowed)
    }

    func testTimeoutsStayTimeouts() async {
        runner.handler = { _ in throw ScriptError.timedOut }
        let appleScriptError = await error()
        XCTAssertEqual(appleScriptError, .timedOut)

        settings.isShortcutVerified = true
        settings.method = .shortcut
        let shortcutError = await error()
        XCTAssertEqual(shortcutError, .timedOut)
        XCTAssertEqual(settings.permission(for: .notes), .unknown)
        XCTAssertEqual(settings.permission(for: .shortcutsEvents), .unknown)
    }

    func testFallingBackStillWorksForOtherShortcutFailures() async throws {
        settings.isShortcutVerified = true
        settings.method = .shortcut
        runner.handler = { call in
            if call.script == AppleNotesDestination.shortcutScript { throw ScriptError.failed("odd") }
        }

        let receipt = try await destination.save(Note(text: "note", monospaced: false))

        XCTAssertEqual(receipt.warning, "Saved directly. The Shortcut didn't respond")
        XCTAssertEqual(settings.permission(for: .notes), .allowed)
        XCTAssertEqual(settings.permission(for: .shortcutsEvents), .unknown)
    }

    // MARK: - Order and changes
    func testTheMethodsComeInTheOrderOfTheSettingsAndTheMenu() {
        XCTAssertEqual(AppleNotesMethod.allCases, [.appleScript, .shortcut])
        XCTAssertEqual(destination.saveMethods.map(\.id), AppleNotesMethod.allCases.map(\.rawValue))
        XCTAssertEqual(destination.saveMethods.map(\.title), ["AppleScript", "Shortcuts"])
    }

    func testTheDestinationAnnouncesChangesToItsSettings() {
        var announced = 0
        let observation = destination.changes.sink { announced += 1 }

        settings.method = .shortcut
        let afterMethod = announced
        settings.isShortcutVerified = true
        let afterVerification = announced
        settings.record(.denied, for: .notes)

        XCTAssertGreaterThan(afterMethod, 0)
        XCTAssertGreaterThan(afterVerification, afterMethod)
        XCTAssertGreaterThan(announced, afterVerification)
        observation.cancel()
    }

    func testAChangeMadeThroughTheDestinationIsAnnouncedToo() {
        var announced = 0
        let observation = destination.changes.sink { announced += 1 }

        destination.selectSaveMethod(id: shortcut)

        XCTAssertGreaterThan(announced, 0)
        observation.cancel()
    }
}
