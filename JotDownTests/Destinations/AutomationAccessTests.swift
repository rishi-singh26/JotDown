import Combine
import XCTest
@testable import JotDown

@MainActor
final class AutomationAccessTests: XCTestCase {
    private var store: TestStore!
    private var checker: FakeAutomationChecker!
    private var lookup: FakeShortcutLookup!
    private var access: AutomationAccess!

    private let notes = AutomationTarget.notes.bundleID
    private let shortcuts = AutomationTarget.shortcutsEvents.bundleID

    override func setUp() async throws {
        store = TestStore()
        checker = FakeAutomationChecker()
        lookup = FakeShortcutLookup()
        access = AutomationAccess(checker: checker, shortcuts: lookup, settings: store.notesSettings)
    }

    override func tearDown() async throws {
        store.remove()
    }

    func testNothingIsKnownAtFirst() {
        XCTAssertEqual(access.status(of: .notes), .targetNotRunning)
        XCTAssertFalse(access.isRequesting)
    }

    func testRefreshReadsBothTargetsAndRemembersThem() async {
        checker.statuses = [notes: .allowed, shortcuts: .denied]

        await access.refresh()

        XCTAssertEqual(access.status(of: .notes), .allowed)
        XCTAssertEqual(access.status(of: .shortcutsEvents), .denied)
        XCTAssertEqual(store.notesSettings.permission(for: .notes), .allowed)
        XCTAssertEqual(store.notesSettings.permission(for: .shortcutsEvents), .denied)
        XCTAssertTrue(checker.requested.isEmpty, "Refreshing must not ask the user")
    }

    func testAnAppWhichIsNotRunningKeepsWhatWasRemembered() async {
        store.notesSettings.record(.allowed, for: .notes)
        checker.statuses = [notes: .targetNotRunning]

        await access.refresh()

        XCTAssertEqual(access.status(of: .notes), .allowed)
        XCTAssertEqual(store.notesSettings.permission(for: .notes), .allowed)
    }

    func testARememberedAnswerIsShownBeforeTheFirstRefresh() {
        store.notesSettings.record(.denied, for: .notes)

        XCTAssertEqual(access.status(of: .notes), .denied)
        XCTAssertEqual(access.status(of: .shortcutsEvents), .targetNotRunning)
    }

    func testAFreshAnswerBeatsTheRememberedOne() async {
        store.notesSettings.record(.denied, for: .notes)
        checker.statuses = [notes: .allowed]

        await access.refresh()

        XCTAssertEqual(access.status(of: .notes), .allowed)
        XCTAssertEqual(store.notesSettings.permission(for: .notes), .allowed)
    }

    func testRequestAsksOnlyForThatTarget() async {
        checker.requestResults = [shortcuts: .allowed]

        await access.request(.shortcutsEvents)

        XCTAssertEqual(checker.requested, [shortcuts])
        XCTAssertEqual(access.status(of: .shortcutsEvents), .allowed)
        XCTAssertEqual(store.notesSettings.permission(for: .shortcutsEvents), .allowed)
        XCTAssertEqual(store.notesSettings.permission(for: .notes), .unknown)
    }

    func testADeniedRequestIsRemembered() async {
        checker.requestResults = [notes: .denied]

        await access.request(.notes)

        XCTAssertEqual(access.status(of: .notes), .denied)
        XCTAssertEqual(store.notesSettings.permission(for: .notes), .denied)
    }

    func testEitherOrBothTargetsCanBeAllowed() async {
        await access.request(.notes)
        XCTAssertEqual(access.status(of: .notes), .allowed)
        XCTAssertEqual(access.status(of: .shortcutsEvents), .targetNotRunning)

        await access.request(.shortcutsEvents)
        XCTAssertEqual(access.status(of: .notes), .allowed)
        XCTAssertEqual(access.status(of: .shortcutsEvents), .allowed)
    }

    func testARequestWithoutAnAnswerRemembersNothing() async {
        checker.requestResults = [notes: .targetNotRunning]

        await access.request(.notes)

        XCTAssertEqual(store.notesSettings.permission(for: .notes), .unknown)
    }

    func testRequestingIsReportedWhileItRuns() async {
        let observed = expectation(description: "request started")
        let release = expectation(description: "request may finish")
        checker.beforeRequest = {
            observed.fulfill()
            await XCTWaiter.fulfillment(of: [release], timeout: 5)
        }

        let task = Task { await access.request(.notes) }
        await fulfillment(of: [observed], timeout: 5)

        XCTAssertTrue(access.isRequesting)
        XCTAssertTrue(access.requesting.contains(.notes))
        XCTAssertFalse(access.requesting.contains(.shortcutsEvents))

        release.fulfill()
        await task.value
        XCTAssertFalse(access.isRequesting)
    }

    func testTheSameTargetIsNotRequestedTwiceAtOnce() async {
        let observed = expectation(description: "request started")
        let release = expectation(description: "request may finish")
        checker.beforeRequest = {
            observed.fulfill()
            await XCTWaiter.fulfillment(of: [release], timeout: 5)
        }

        let first = Task { await access.request(.notes) }
        await fulfillment(of: [observed], timeout: 5)
        await access.request(.notes)

        XCTAssertEqual(checker.requested, [notes])
        release.fulfill()
        await first.value
    }

    // MARK: - Check
    func testCheckAsksBothAppsAndNeverPrompts() async {
        await access.check()

        XCTAssertEqual(checker.checked, [notes, shortcuts])
        XCTAssertTrue(checker.requested.isEmpty, "A check must not show the macOS prompt")
    }

    func testCheckShowsAndRemembersWhatItFinds() async {
        checker.checkResults = [notes: .allowed, shortcuts: .denied]

        await access.check()

        XCTAssertEqual(access.status(of: .notes), .allowed)
        XCTAssertEqual(access.status(of: .shortcutsEvents), .denied)
        XCTAssertEqual(store.notesSettings.permission(for: .notes), .allowed)
        XCTAssertEqual(store.notesSettings.permission(for: .shortcutsEvents), .denied)
    }

    func testCheckFixesAWrongRememberedAnswer() async {
        store.notesSettings.record(.denied, for: .notes)
        store.notesSettings.record(.allowed, for: .shortcutsEvents)
        checker.checkResults = [notes: .allowed, shortcuts: .denied]

        await access.check()

        XCTAssertEqual(store.notesSettings.permission(for: .notes), .allowed)
        XCTAssertEqual(store.notesSettings.permission(for: .shortcutsEvents), .denied)
    }

    func testCheckForgetsAPermissionWhichWasTakenBack() async {
        store.notesSettings.record(.allowed, for: .notes)
        checker.checkResults = [notes: .notDetermined, shortcuts: .notDetermined]

        await access.check()

        XCTAssertEqual(store.notesSettings.permission(for: .notes), .unknown)
        XCTAssertEqual(access.status(of: .notes), .notDetermined, "It is shown as not asked, not as allowed")
    }

    func testCheckKeepsWhatWasRememberedWhenAnAppCannotBeStarted() async {
        store.notesSettings.record(.allowed, for: .notes)
        checker.checkResults = [notes: .targetNotRunning, shortcuts: .targetNotRunning]

        await access.check()

        XCTAssertEqual(store.notesSettings.permission(for: .notes), .allowed)
        XCTAssertEqual(access.status(of: .notes), .allowed)
    }

    func testCheckClearsVerificationWhenTheShortcutIsGone() async {
        store.notesSettings.isShortcutVerified = true
        store.notesSettings.method = .shortcut
        lookup.result = false

        await access.check()

        XCTAssertFalse(store.notesSettings.isShortcutVerified)
        XCTAssertEqual(store.notesSettings.method, .appleScript)
        XCTAssertEqual(access.shortcutFound, false)
        XCTAssertEqual(lookup.asked, [AppleNotesDestination.shortcutName])
    }

    func testCheckKeepsVerificationWhenTheShortcutIsThere() async {
        store.notesSettings.isShortcutVerified = true
        store.notesSettings.method = .shortcut
        lookup.result = true

        await access.check()

        XCTAssertTrue(store.notesSettings.isShortcutVerified)
        XCTAssertEqual(store.notesSettings.method, .shortcut)
        XCTAssertEqual(access.shortcutFound, true)
    }

    func testCheckNeverVerifiesAShortcut() async {
        lookup.result = true

        await access.check()

        XCTAssertFalse(store.notesSettings.isShortcutVerified, "Only Verify, which runs the shortcut, can do that")
    }

    func testCheckChangesNothingWhenTheShortcutsCannotBeListed() async {
        store.notesSettings.isShortcutVerified = true
        lookup.result = nil

        await access.check()

        XCTAssertTrue(store.notesSettings.isShortcutVerified)
        XCTAssertNil(access.shortcutFound)
    }

    func testNothingIsFoundBeforeACheck() {
        XCTAssertNil(access.shortcutFound)
        XCTAssertFalse(access.isChecking)
        XCTAssertTrue(lookup.asked.isEmpty)
    }

    func testCheckingIsReportedWhileItRuns() async {
        let observed = expectation(description: "check started")
        observed.assertForOverFulfill = false // it is called for each app
        let release = Gate()
        checker.beforeCheck = {
            observed.fulfill()
            await release.wait()
        }

        let task = Task { await access.check() }
        await fulfillment(of: [observed], timeout: 5)
        XCTAssertTrue(access.isChecking)

        release.open()
        await task.value
        XCTAssertFalse(access.isChecking)
    }

    func testACheckIsNotStartedWhileOneRuns() async {
        let observed = expectation(description: "check started")
        observed.assertForOverFulfill = false // it is called for each app
        let release = Gate()
        checker.beforeCheck = {
            observed.fulfill()
            await release.wait()
        }

        let first = Task { await access.check() }
        await fulfillment(of: [observed], timeout: 5)
        await access.check()

        XCTAssertEqual(checker.checked, [notes])
        release.open()
        await first.value
    }

    func testARequestIsNotStartedWhileCheckingAndTheOtherWayRound() async {
        let observed = expectation(description: "check started")
        observed.assertForOverFulfill = false // it is called for each app
        let release = Gate()
        checker.beforeCheck = {
            observed.fulfill()
            await release.wait()
        }
        let check = Task { await access.check() }
        await fulfillment(of: [observed], timeout: 5)

        await access.request(.notes)
        XCTAssertTrue(checker.requested.isEmpty)

        release.open()
        await check.value

        let requestStarted = expectation(description: "request started")
        let requestRelease = expectation(description: "request may finish")
        checker.beforeRequest = {
            requestStarted.fulfill()
            await XCTWaiter.fulfillment(of: [requestRelease], timeout: 5)
        }
        let request = Task { await access.request(.notes) }
        await fulfillment(of: [requestStarted], timeout: 5)
        let checksBefore = checker.checked.count

        await access.check()
        XCTAssertEqual(checker.checked.count, checksBefore, "No check while the user is being asked")

        requestRelease.fulfill()
        await request.value
    }

    func testRefreshStillLeavesTheRememberedAnswerWhenNotAsked() async {
        store.notesSettings.record(.allowed, for: .notes)
        checker.statuses = [notes: .notDetermined]

        await access.refresh()

        XCTAssertEqual(store.notesSettings.permission(for: .notes), .allowed, "Only a check, which starts the app, trusts that answer")
    }
}

@MainActor
final class AutomationAccessForgettingTests: XCTestCase {
    func testAnAnswerWhichWasForgottenIsNotShownAnyMore() async {
        let store = TestStore()
        defer { store.remove() }
        let checker = FakeAutomationChecker()
        checker.statuses = [AutomationTarget.notes.bundleID: .allowed]
        let access = AutomationAccess(checker: checker, shortcuts: FakeShortcutLookup(), settings: store.notesSettings)
        await access.refresh()
        XCTAssertEqual(access.status(of: .notes), .allowed)

        store.notesSettings.record(.notDetermined, for: .notes, afterCheck: true) // forgets what was remembered

        XCTAssertEqual(access.status(of: .notes), .targetNotRunning)
    }

    func testTheViewsAreToldWhenWhatWasRememberedChanges() async throws {
        let store = TestStore()
        defer { store.remove() }
        let access = AutomationAccess(checker: FakeAutomationChecker(), shortcuts: FakeShortcutLookup(), settings: store.notesSettings)
        let told = expectation(description: "told")
        told.assertForOverFulfill = false
        let observation = access.objectWillChange.sink { told.fulfill() }

        store.notesSettings.record(.denied, for: .notes)

        await fulfillment(of: [told], timeout: 2)
        observation.cancel()
    }
}
