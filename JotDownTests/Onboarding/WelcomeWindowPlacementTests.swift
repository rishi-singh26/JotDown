import XCTest
import AppKit
@testable import JotDown

/// The welcome window opens where it stays: sized and centered before it is shown
@MainActor
final class WelcomeWindowPlacementTests: XCTestCase {
    private var store: TestStore!
    private var controller: WelcomeWindowController!

    override func setUp() async throws {
        store = TestStore()
        let model = WelcomeModel(
            destination: AppleNotesDestination(settings: store.notesSettings, runner: FakeScriptRunner()),
            checker: FakeAutomationChecker(), shortcuts: FakeShortcutLookup()
        )
        controller = WelcomeWindowController(model: model, onClose: {})
    }

    override func tearDown() async throws {
        controller.window?.close()
        store.remove()
    }

    func testTheWindowHasItsSizeBeforeItIsShown() throws {
        let frame = try XCTUnwrap(controller.window).frame

        XCTAssertGreaterThan(frame.width, 0)
        XCTAssertGreaterThan(frame.height, 0)
    }

    func testTheWindowIsCenteredHorizontallyOnItsScreenBeforeItIsShown() throws {
        let window = try XCTUnwrap(controller.window)
        let screen = try XCTUnwrap(window.screen ?? NSScreen.main).visibleFrame

        XCTAssertEqual(window.frame.midX, screen.midX, accuracy: 1)
        XCTAssertTrue(screen.contains(window.frame), "It is placed on the screen, not around an empty frame")
    }

    func testShowingTheWindowDoesNotMoveOrResizeIt() async throws {
        let window = try XCTUnwrap(controller.window)
        let before = window.frame
        let presenter = WindowPresenter()
        presenter.activateApp = {}

        presenter.show(controller)
        for _ in 0..<4 {
            try await Task.sleep(for: .milliseconds(120))
            XCTAssertEqual(window.frame, before, "No jump after it is shown")
        }
    }

    /// VoiceOver stays inside a scroll area until told to leave it, so it could not reach the buttons
    /// below the page. A page only scrolls when it does not fit, which none of them may need to
    func testNoPageIsInAScrollArea() async throws {
        let checker = FakeAutomationChecker()
        checker.requestResults = [
            AutomationTarget.notes.bundleID: .denied,
            AutomationTarget.shortcutsEvents.bundleID: .denied
        ]
        let runner = FakeScriptRunner()
        let model = WelcomeModel(
            destination: AppleNotesDestination(settings: store.notesSettings, runner: runner),
            checker: checker, shortcuts: FakeShortcutLookup()
        )
        // The tallest each page gets: everything refused, with the explanations shown
        await model.allow(.notes)
        await model.allow(.shortcutsEvents)
        runner.handler = { _ in throw ScriptError.permissionDenied }
        await model.verify()

        try await assertNoScrollArea(model)

        // And with a verified shortcut, which adds the choice of how to send
        for _ in WelcomeStep.allCases { model.back() }
        store.notesSettings.isShortcutVerified = true
        try await assertNoScrollArea(model)
    }

    private func assertNoScrollArea(_ model: WelcomeModel) async throws {
        let controller = WelcomeWindowController(model: model, onClose: {})
        let window = try XCTUnwrap(controller.window)
        window.orderFront(nil)
        defer {
            window.delegate = nil // closing must not mark the model closed for the next round
            window.close()
        }
        for step in WelcomeStep.allCases {
            try await Task.sleep(for: .milliseconds(300))
            XCTAssertNil(window.contentView?.firstDescendant(ofType: NSScrollView.self), "Step \(step.number) scrolls")
            model.next()
        }
    }
}
