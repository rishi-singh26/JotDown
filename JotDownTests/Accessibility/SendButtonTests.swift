import XCTest
import SwiftUI
@testable import JotDown

/// SwiftUI's views cannot be read from outside, not even through the accessibility tree, which SwiftUI
/// only builds while an assistive app asks for it. A button which can take the keyboard focus gets a
/// key view proxy, and a disabled one does not, so the proxies tell whether the button is really disabled
@MainActor
final class SendButtonTests: XCTestCase {
    private func focusableControls(phase: SendButton.Phase, isEnabled: Bool) -> Int {
        let view = SendButton(phase: phase, isEnabled: isEnabled) {}.frame(width: 200, height: 60)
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

    func testAnEnabledButtonCanBeReached() {
        XCTAssertEqual(focusableControls(phase: .idle, isEnabled: true), 1)
    }

    func testAButtonWithNothingToSendIsReallyDisabled() {
        XCTAssertEqual(focusableControls(phase: .idle, isEnabled: false), 0)
    }

    func testTheButtonIsDisabledWhileSending() {
        XCTAssertEqual(focusableControls(phase: .sending, isEnabled: false), 0)
    }

    func testTheShortcutIsSpokenInTheHint() {
        XCTAssertEqual(SendButton.shortcutSymbols, "⌘S")
        XCTAssertEqual(AccessibilityText.shortcutHint(SendButton.shortcutSymbols), "Shortcut Command S")
    }
}
