import XCTest
import SwiftUI
import KeyboardShortcuts
@testable import JotDown

@MainActor
final class SettingsTests: XCTestCase {
    func testTabs() throws {
        let controller = SettingsWindowController()
        let tabs = try XCTUnwrap(controller.window?.contentViewController as? SettingsTabViewController)

        XCTAssertEqual(tabs.tabViewItems.map(\.label), ["Settings", "Shortcuts", "About"])
        XCTAssertTrue(tabs.tabViewItems.allSatisfy { $0.image != nil })
    }

    func testViewsRender() {
        assertRenders(SettingsView())
        assertRenders(ShortcutsSetupView())
        assertRenders(AboutView())
        assertRenders(MacCustomSection(header: "Header", footer: "Footer") { Text("Content") })
        assertRenders(QuickPadView(onQuit: {}, openSettings: {}))
        assertRenders(QuickPadView(onQuit: {}, openSettings: {}, isWindow: true))
    }

    private func assertRenders(_ view: some View, file: StaticString = #filePath, line: UInt = #line) {
        let window = NSWindow(contentViewController: NSHostingController(rootView: view.frame(width: 600, height: 500)))
        window.isReleasedWhenClosed = false
        window.orderFront(nil)
        window.layoutIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        XCTAssertGreaterThan(window.contentView?.fittingSize.height ?? 0, 0, file: file, line: line)
        window.close()
    }

    func testConstants() {
        XCTAssertNotNil(URL(string: AppConstants.shortcutURL))
        XCTAssertNotNil(KeyboardShortcuts.Name.toggleMenuBarPopup.defaultShortcut)
        XCTAssertNotNil(KeyboardShortcuts.Name.toggleJotDownWindow.defaultShortcut)
    }
}
