import XCTest
@testable import JotDown

@MainActor
final class WindowPresenterTests: XCTestCase {
    private var presenter: WindowPresenter!
    private var controllers: [NSWindowController] = []
    private var activations = 0
    private var policyBefore: NSApplication.ActivationPolicy = .accessory

    override func setUp() async throws {
        policyBefore = NSApp.activationPolicy()
        presenter = WindowPresenter()
        presenter.activateApp = { [unowned self] in activations += 1 }
        activations = 0
    }

    override func tearDown() async throws {
        controllers.forEach { $0.window?.close() }
        controllers = []
        NSApp.setActivationPolicy(policyBefore)
    }

    private func makeController() -> NSWindowController {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let controller = NSWindowController(window: window)
        controllers.append(controller)
        return controller
    }

    func testShowingAWindowPutsTheAppInTheDockAndBringsItToTheFront() throws {
        let controller = makeController()

        presenter.show(controller)

        XCTAssertEqual(NSApp.activationPolicy(), .regular)
        XCTAssertTrue(try XCTUnwrap(controller.window).isVisible)
        XCTAssertGreaterThan(activations, 0, "The app is asked to take focus")
        XCTAssertEqual(presenter.openWindowCount, 1)
    }

    func testShowingTheSameWindowAgainCountsItOnce() {
        let controller = makeController()

        presenter.show(controller)
        presenter.show(controller)

        XCTAssertEqual(presenter.openWindowCount, 1)
    }

    func testTheDockIconStaysUntilTheLastWindowCloses() {
        let first = makeController()
        let second = makeController()
        presenter.show(first)
        presenter.show(second)

        presenter.didClose(first)
        XCTAssertEqual(NSApp.activationPolicy(), .regular, "One window is still open")
        XCTAssertEqual(presenter.openWindowCount, 1)

        presenter.didClose(second)
        XCTAssertEqual(NSApp.activationPolicy(), .accessory)
        XCTAssertEqual(presenter.openWindowCount, 0)
    }

    func testClosingAWindowWhichWasNeverShownIsHarmless() {
        presenter.show(makeController())

        presenter.didClose(makeController())

        XCTAssertEqual(presenter.openWindowCount, 1)
        XCTAssertEqual(NSApp.activationPolicy(), .regular)
    }

    func testAWindowCanBeShownAgainAfterItWasClosed() {
        let controller = makeController()
        presenter.show(controller)
        presenter.didClose(controller)

        presenter.show(controller)

        XCTAssertEqual(NSApp.activationPolicy(), .regular)
        XCTAssertEqual(presenter.openWindowCount, 1)
    }

    // MARK: - Closing is noticed without being told
    func testClosingTheWindowTakesTheAppOutOfTheDock() {
        let controller = makeController()
        presenter.show(controller)

        controller.window?.close()

        XCTAssertEqual(presenter.openWindowCount, 0)
        XCTAssertEqual(NSApp.activationPolicy(), .accessory)
    }

    func testTheDockIconStaysWhileAnotherWindowIsOpenAfterOneClosesByItself() {
        let first = makeController()
        let second = makeController()
        presenter.show(first)
        presenter.show(second)

        first.window?.close()

        XCTAssertEqual(presenter.openWindowCount, 1)
        XCTAssertEqual(NSApp.activationPolicy(), .regular)
    }

    func testAWindowWhichClosedByItselfCanBeShownAndClosedAgain() {
        let controller = makeController()
        presenter.show(controller)
        controller.window?.close()

        presenter.show(controller)
        XCTAssertEqual(presenter.openWindowCount, 1)
        controller.window?.close()

        XCTAssertEqual(presenter.openWindowCount, 0)
        XCTAssertEqual(NSApp.activationPolicy(), .accessory)
    }

    func testClosingTwiceCountsOnce() {
        let first = makeController()
        let second = makeController()
        presenter.show(first)
        presenter.show(second)

        first.window?.close()
        presenter.didClose(first)

        XCTAssertEqual(presenter.openWindowCount, 1, "The other window is still open")
    }

    func testAWindowShownAgainRightAfterClosingStaysOpen() async {
        let controller = makeController()
        presenter.show(controller)

        controller.window?.close()
        presenter.show(controller)
        await Task.yield()
        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(presenter.openWindowCount, 1, "A late close notice must not forget the open window")
        XCTAssertEqual(NSApp.activationPolicy(), .regular)
    }
}
