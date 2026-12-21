import XCTest
import SwiftUI
@testable import JotDown

/// SwiftUI's own views cannot be read from outside, so the toolbar's controls are counted by the
/// key view proxies SwiftUI adds for each one that can take the keyboard focus
@MainActor
final class DestinationPickerVisibilityTests: XCTestCase {
    private var store: TestStore!
    private var container: AppContainer!

    override func setUp() async throws {
        store = TestStore()
        container = AppContainer(defaults: store.defaults, runner: FakeScriptRunner())
    }

    override func tearDown() async throws {
        store.remove()
    }

    private func controls(inWindow: Bool) -> Int {
        let view = QuickPadView(settings: container.settings, model: container.editor, isWindow: inWindow)
            .frame(width: 600, height: 450)
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.isReleasedWhenClosed = false
        window.orderFront(nil)
        window.layoutIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))
        defer { window.close() }
        return count(window.contentView)
    }

    private func count(_ view: NSView?) -> Int {
        guard let view else { return 0 }
        return (String(describing: type(of: view)).contains("KeyViewProxy") ? 1 : 0) + view.subviews.reduce(0) { $0 + count($1) }
    }

    func testBothToolbarsShowThePickerByDefault() {
        let popup = controls(inWindow: false)
        let window = controls(inWindow: true)
        XCTAssertEqual(popup, window)
        container.settings.showsDestinationInPopup = false
        container.settings.showsDestinationInWindow = false
        XCTAssertEqual(controls(inWindow: false), popup - 1)
        XCTAssertEqual(controls(inWindow: true), window - 1)
    }

    func testTurningItOffForThePopupLeavesTheWindowAlone() {
        let popup = controls(inWindow: false)
        let window = controls(inWindow: true)
        container.settings.showsDestinationInPopup = false
        XCTAssertEqual(controls(inWindow: false), popup - 1)
        XCTAssertEqual(controls(inWindow: true), window)
    }

    func testTurningItOffForTheWindowLeavesThePopupAlone() {
        let popup = controls(inWindow: false)
        let window = controls(inWindow: true)
        container.settings.showsDestinationInWindow = false
        XCTAssertEqual(controls(inWindow: false), popup)
        XCTAssertEqual(controls(inWindow: true), window - 1)
    }

    func testTurningItBackOnBringsThePickerBack() {
        let popup = controls(inWindow: false)
        container.settings.showsDestinationInPopup = false
        XCTAssertEqual(controls(inWindow: false), popup - 1)
        container.settings.showsDestinationInPopup = true
        XCTAssertEqual(controls(inWindow: false), popup)
    }

    func testTheOtherButtonsStayWhenThePickerIsOff() {
        container.settings.showsDestinationInPopup = false
        container.settings.showsDestinationInWindow = false
        // Send is disabled while there is nothing to send, so it cannot take the focus
        XCTAssertEqual(controls(inWindow: false), 2, "Open in window and More")
        XCTAssertEqual(controls(inWindow: true), 2, "Pin and More")

        container.settings.noteText = "something to send"
        XCTAssertEqual(controls(inWindow: false), 3, "Open in window, More and Send")
        XCTAssertEqual(controls(inWindow: true), 3, "Pin, More and Send")
    }

    func testTheChoiceDoesNotChangeTheDestination() {
        let before = container.editor.destinationID
        container.settings.showsDestinationInPopup = false
        container.settings.showsDestinationInWindow = false
        XCTAssertEqual(container.editor.destinationID, before)
    }
}
