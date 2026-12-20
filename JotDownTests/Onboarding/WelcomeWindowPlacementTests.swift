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
        controller = WelcomeWindowController(settings: store.notesSettings, onClose: {})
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
}
