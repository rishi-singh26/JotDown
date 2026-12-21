import XCTest
import ServiceManagement
@testable import JotDown

private final class FakeLoginItem: LoginItemService {
    var status: SMAppService.Status = .notRegistered
    func register() throws { status = .requiresApproval }
    func unregister() throws { status = .notRegistered }
}

@MainActor
final class WelcomeModelTests: XCTestCase {
    private var store: TestStore!
    private var checker: FakeAutomationChecker!
    private var shortcuts: FakeShortcutLookup!
    private var runner: FakeScriptRunner!
    private var announcer: FakeAnnouncer!
    private var login: FakeLoginItem!
    private var opened: [URL] = []
    private var model: WelcomeModel!

    private let notes = AutomationTarget.notes.bundleID
    private let events = AutomationTarget.shortcutsEvents.bundleID

    override func setUp() async throws {
        store = TestStore()
        checker = FakeAutomationChecker()
        shortcuts = FakeShortcutLookup()
        runner = FakeScriptRunner()
        announcer = FakeAnnouncer()
        login = FakeLoginItem()
        opened = []
        model = WelcomeModel(
            destination: AppleNotesDestination(settings: store.notesSettings, runner: runner),
            checker: checker, shortcuts: shortcuts, loginService: login, announcer: announcer,
            open: { [unowned self] in opened.append($0) }
        )
    }

    override func tearDown() async throws { store.remove() }

    func testThePagesStopAtBothEnds() {
        model.back()
        XCTAssertEqual(model.step, .welcome)
        for _ in 0..<10 { model.next() }
        XCTAssertEqual(model.step, .finish)
        XCTAssertTrue(model.isLastStep)
    }

    func testEachPageAsksForTheFocusOnItsTitle() {
        model.next()
        XCTAssertEqual(model.focusRequest?.focus, .title)
        XCTAssertEqual(model.titleLabel, "Step 2 of 4, Allow Apple Notes")
    }

    func testAllowingNotesMovesTheFocusToTheResultWithoutAnnouncing() async {
        model.next()

        await model.allow(.notes)

        XCTAssertEqual(model.focusRequest?.focus, .permission(.notes))
        XCTAssertEqual(model.statusLabel(of: .notes), "Notes: Allowed")
        XCTAssertEqual(model.savingState, .ready(.appleScript))
        XCTAssertEqual(announcer.spoken, [])
    }

    func testNotAskedYetIsNotCalledBlocked() {
        XCTAssertEqual(model.savingState, .willAsk)
    }

    func testARefusalIsSaidOnTheFollowingPages() async {
        checker.requestResults[notes] = .denied
        model.next()
        await model.allow(.notes)

        XCTAssertEqual(model.savingState, .blocked(.notes))
        XCTAssertTrue(model.statusLabel(of: .notes).contains("can’t be saved yet"))
        model.next()
        XCTAssertTrue(model.titleLabel.contains("can’t be saved yet"))
    }

    func testAnAnswerWhichArrivesOnAnotherPageIsAnnounced() async {
        let gate = Gate()
        checker.beforeRequest = { await gate.wait() }
        model.next()
        let request = Task { await model.allow(.notes) }
        while checker.requested.isEmpty { await Task.yield() }
        model.next()

        gate.open()
        await request.value

        XCTAssertEqual(model.focusRequest?.focus, .title)
        XCTAssertEqual(announcer.spoken, ["Notes: Allowed"])
    }

    func testNothingIsSaidAfterTheWindowClosed() async {
        let gate = Gate()
        checker.beforeRequest = { await gate.wait() }
        let request = Task { await model.allow(.notes) }
        while checker.requested.isEmpty { await Task.yield() }
        model.next()
        model.isClosed = true

        gate.open()
        await request.value

        XCTAssertEqual(announcer.spoken, [])
    }

    func testAnAppWhichCannotBeAskedIsSaidSo() async {
        checker.requestResults[notes] = .targetNotRunning

        await model.allow(.notes)

        XCTAssertEqual(model.statusTitle(of: .notes), "Couldn’t ask")
        XCTAssertEqual(model.statusLabel(of: .notes), "Couldn’t ask Notes. Try again.")
    }

    func testComingBackFromPrivacySettingsChecksWhatWasDenied() async {
        checker.requestResults[notes] = .denied
        model.next()
        await model.allow(.notes)
        model.openPrivacySettings()
        XCTAssertEqual(opened, [AppleNotesDestination.automationSettingsURL!])

        // Notes is not running, so only a check can tell that it was allowed
        await model.appBecameActive()

        XCTAssertEqual(checker.checked, [notes])
        XCTAssertEqual(model.access.status(of: .notes), .allowed)
        XCTAssertEqual(model.focusRequest?.focus, .permission(.notes))
    }

    func testAnAppWhichIsRunningMovesTheFocusToo() async {
        checker.requestResults[notes] = .denied
        model.next()
        await model.allow(.notes)
        model.openPrivacySettings()
        let request = model.focusRequest

        checker.statuses[notes] = .allowed
        await model.appBecameActive()

        XCTAssertNotEqual(model.focusRequest, request)
        XCTAssertEqual(model.focusRequest?.focus, .permission(.notes))
    }

    func testAResultForAPageWhichWasLeftIsAnnounced() async {
        checker.requestResults[notes] = .denied
        model.next()
        await model.allow(.notes)
        model.openPrivacySettings()
        model.next()

        await model.appBecameActive()

        XCTAssertEqual(model.focusRequest?.focus, .title)
        XCTAssertEqual(announcer.spoken, ["Notes: Allowed"])
    }

    func testCouldNotAskIsForgottenOnceAllowedElsewhere() async {
        checker.requestResults[notes] = .targetNotRunning
        await model.allow(.notes)

        store.notesSettings.record(.allowed, for: .notes)

        XCTAssertEqual(model.statusTitle(of: .notes), "Allowed")
        XCTAssertEqual(model.statusLabel(of: .notes), "Notes: Allowed")
    }

    func testAFailureIsForgottenOnceVerifiedElsewhere() async {
        runner.handler = { _ in throw ScriptError.timedOut }
        await model.verify()

        store.notesSettings.isShortcutVerified = true

        XCTAssertNil(model.verificationFailure)
        XCTAssertEqual(model.verificationLabel, "Shortcut: Verified")
    }

    func testNoVerificationWhileAPermissionIsBeingAsked() async {
        let gate = Gate()
        checker.beforeRequest = { await gate.wait() }
        let request = Task { await model.allow(.shortcutsEvents) }
        while checker.requested.isEmpty { await Task.yield() }

        await model.verify()

        XCTAssertEqual(runner.calls.count, 0)
        gate.open()
        await request.value
    }

    func testNoPermissionRequestWhileVerifying() async {
        let gate = Gate()
        runner.handler = { _ in await gate.wait() }
        let verification = Task { await model.verify() }
        while !model.verifier.isVerifying { await Task.yield() }

        await model.allow(.shortcutsEvents)

        XCTAssertEqual(checker.requested, [])
        gate.open()
        await verification.value
    }

    func testComingBackWithoutHavingOpenedSettingsStartsNoApp() async {
        checker.requestResults[notes] = .denied
        await model.allow(.notes)

        await model.appBecameActive()

        XCTAssertEqual(checker.checked, [])
    }

    func testTheAddedShortcutIsAnnouncedOnceItIsThere() async {
        model.addShortcut()
        shortcuts.result = false
        await model.appBecameActive()
        XCTAssertFalse(model.isShortcutAdded)

        shortcuts.result = true
        await model.appBecameActive()
        await model.appBecameActive()

        XCTAssertTrue(model.isShortcutAdded)
        XCTAssertEqual(announcer.spoken, [AccessibilityText.Welcome.shortcutAdded])
    }

    func testShortcutsCanOnlyBeChosenOnceVerified() async {
        model.select(.shortcut)
        XCTAssertEqual(store.notesSettings.method, .appleScript)
        model.next()
        model.next()

        await model.verify()

        XCTAssertEqual(model.verificationTitle, "Verified")
        XCTAssertEqual(model.focusRequest?.focus, .verification)
        XCTAssertEqual(store.notesSettings.method, .appleScript, "Verifying does not choose it")
        model.select(.shortcut)
        XCTAssertEqual(model.savingState, .ready(.shortcut))
    }

    func testAFailedVerificationSaysWhy() async {
        let cases: [(ScriptError, String)] = [
            (.permissionDenied, "not allowed"),
            (.shortcutNotFound, "not found"),
            (.timedOut, "in time"),
            (.failed("x"), "did not run")
        ]
        for (error, words) in cases {
            runner.handler = { _ in throw error }
            await model.verify()

            XCTAssertEqual(model.verificationTitle, "Failed")
            XCTAssertTrue(model.verificationLabel.contains(words), model.verificationLabel)
        }
    }

    func testARefusedVerificationIsRemembered() async {
        runner.handler = { _ in throw ScriptError.permissionDenied }

        await model.verify()

        XCTAssertEqual(store.notesSettings.permission(for: .shortcutsEvents), .denied)
    }

    func testLoginItemWaitingForApprovalIsShown() {
        model.launchAtLogin.setEnabled(true)

        XCTAssertTrue(model.launchAtLogin.requiresApproval)
    }

    // MARK: - Help
    func testAReportWhichIsNotConfirmedOpensNothing() {
        var opened = 0
        let help = HelpActions(open: { _ in opened += 1; return true }, confirmsReport: { false })

        help.reportIssue()

        XCTAssertEqual(opened, 0)
    }

    func testTheReportCarriesTheVersions() throws {
        var url: URL?
        var help = HelpActions(open: { url = $0; return true }, confirmsReport: { true })
        help.info = AboutInfo(version: "1.2.3", build: "4")
        help.systemVersion = "26.0"

        help.reportIssue()

        let components = try XCTUnwrap(URLComponents(url: try XCTUnwrap(url), resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.scheme, "mailto")
        XCTAssertEqual(components.path, AppLinks.email)
        XCTAssertEqual(components.queryItems?.first?.value, "JotDown issue")
        let body = try XCTUnwrap(components.queryItems?.last?.value)
        XCTAssertTrue(body.contains("Version 1.2.3 (4)") && body.contains("macOS 26.0"))
    }

    func testTheAddressIsGivenWhenNoMailAppOpens() {
        var offered: [String] = []
        let help = HelpActions(open: { _ in false }, confirmsReport: { true }, offerAddress: { offered.append($0) })

        help.reportIssue()

        XCTAssertEqual(offered, [AppLinks.email])
    }
}
