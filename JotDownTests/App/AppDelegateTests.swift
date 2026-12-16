import XCTest
import SwiftUI
import KeyboardShortcuts
@testable import JotDown

@MainActor
final class AppDelegateTests: XCTestCase {
    private var delegate: AppDelegate!
    private let frameKey = "NSWindow Frame \(AppEnvironment.windowAutosaveName)"

    override func setUp() async throws {
        delegate = try XCTUnwrap(NSApp.delegate as? AppDelegate)
        closeWindows()
        UserDefaults.standard.removeObject(forKey: frameKey)
    }

    override func tearDown() async throws {
        closeWindows()
        UserDefaults.standard.removeObject(forKey: frameKey)
    }

    private func closeWindows() {
        delegate.jotDownWindowController?.window?.close()
        delegate.settingsWindowController?.window?.close()
    }

    private var menuItems: [NSMenuItem] {
        (NSApp.mainMenu?.items ?? []).flatMap { $0.submenu?.items ?? [] }
    }

    private func item(titled title: String) throws -> NSMenuItem {
        try XCTUnwrap(menuItems.first { $0.title == title }, "No menu item \(title)")
    }

    // MARK: - Launch
    func testStatusItemAndPopoverAreReady() {
        XCTAssertNotNil(delegate.statusItem.button?.image)
        XCTAssertEqual(delegate.popover.behavior, .transient)
        XCTAssertNotNil(delegate.popover.contentViewController)
    }

    func testMenuItems() throws {
        for title in ["Quit JotDown", "Undo", "Redo", "Cut", "Copy", "Paste", "Select All", "Minimize", "Close"] {
            _ = try item(titled: title)
        }
        // macOS renames "Preferences" to "Settings…", so it is found by its shortcut
        let settings = menuItems.filter { $0.keyEquivalent == "," }
        XCTAssertEqual(settings.count, 1)
        XCTAssertEqual(settings.first?.action, #selector(AppDelegate.openSettingsWindow))

        let pin = try item(titled: "Pin/Unpin JotDown Window to Top")
        XCTAssertEqual(pin.keyEquivalent, "p")
        XCTAssertIdentical(pin.target, delegate)
    }

    func testOpenWindowItemShowsTheChosenShortcut() throws {
        let open = try item(titled: "Open JotDown Window")
        XCTAssertLessThanOrEqual(open.keyEquivalent.count, 1)
        if KeyboardShortcuts.getShortcut(for: .toggleJotDownWindow) == KeyboardShortcuts.Name.toggleJotDownWindow.defaultShortcut {
            XCTAssertEqual(open.keyEquivalent, "j")
            XCTAssertEqual(open.keyEquivalentModifierMask, [.command, .option])
        }
    }

    // MARK: - Window
    func testWindowOpensOnceAndCloses() throws {
        delegate.openJotDownWindow()
        let window = try XCTUnwrap(delegate.jotDownWindowController?.window)
        delegate.openJotDownWindow()

        XCTAssertIdentical(delegate.jotDownWindowController?.window, window)
        XCTAssertTrue(window.isVisible)
        XCTAssertTrue(window.styleMask.contains([.titled, .closable, .miniaturizable, .resizable]))

        window.close()
        XCTAssertNil(delegate.jotDownWindowController)
    }

    func testPinIsResetWhenTheWindowCloses() throws {
        delegate.openJotDownWindow()
        delegate.togglePinToTop()
        XCTAssertEqual(delegate.jotDownWindowController?.window?.level, .floating)

        closeWindows()
        XCTAssertFalse(delegate.isPinnedToTop)

        delegate.openJotDownWindow()
        delegate.togglePinToTop()
        XCTAssertEqual(delegate.jotDownWindowController?.window?.level, .floating)

        delegate.togglePinToTop()
        XCTAssertEqual(delegate.jotDownWindowController?.window?.level, .normal)
    }

    func testPinWithoutAWindowDoesNothing() {
        delegate.togglePinToTop()
        XCTAssertFalse(delegate.isPinnedToTop)
    }

    func testWindowFrameIsSavedAndRestored() throws {
        delegate.openJotDownWindow()
        let window = try XCTUnwrap(delegate.jotDownWindowController?.window)
        window.setFrame(NSRect(x: 120, y: 140, width: 720, height: 520), display: true)
        let frame = window.frame
        window.close()

        XCTAssertNotNil(UserDefaults.standard.string(forKey: frameKey))
        delegate.openJotDownWindow()
        XCTAssertEqual(delegate.jotDownWindowController?.window?.frame, frame)
    }

    // MARK: - Dock and popover
    func testDockIconFollowsOpenWindows() {
        delegate.openJotDownWindow()
        delegate.openSettingsWindow()
        XCTAssertEqual(NSApp.activationPolicy(), .regular)

        delegate.jotDownWindowController?.window?.close()
        XCTAssertEqual(NSApp.activationPolicy(), .regular)

        delegate.settingsWindowController?.window?.close()
        XCTAssertNil(delegate.settingsWindowController)
        XCTAssertEqual(NSApp.activationPolicy(), .accessory)
    }

    func testPopoverToggles() async throws {
        delegate.togglePopover()
        XCTAssertTrue(delegate.popover.isShown)

        delegate.togglePopover()
        try await Task.sleep(for: .seconds(1)) // closing is animated
        XCTAssertFalse(delegate.popover.isShown)
    }

    // MARK: - App configuration and view actions
    func testAppStaysRunningInTheMenuBar() {
        XCTAssertFalse(delegate.applicationShouldTerminateAfterLastWindowClosed(NSApp))
        XCTAssertFalse(delegate.applicationShouldHandleReopen(NSApp, hasVisibleWindows: false))
        XCTAssertFalse(delegate.applicationShouldOpenUntitledFile(NSApp))
        XCTAssertTrue(delegate.applicationSupportsSecureRestorableState(NSApp))
    }

    func testPopoverCanOpenSettings() throws {
        let host = try XCTUnwrap(delegate.popover.contentViewController as? NSHostingController<QuickPadView>)

        host.rootView.openSettings()

        XCTAssertNotNil(delegate.settingsWindowController)
    }

    func testWindowCanPinAndOpenSettings() throws {
        delegate.openJotDownWindow()
        let content = try XCTUnwrap(delegate.jotDownWindowController?.window?.contentView)
        let host = try XCTUnwrap(content.subviews.compactMap { $0 as? NSHostingView<QuickPadView> }.first)

        XCTAssertTrue(host.rootView.isWindow)
        host.rootView.togglePin()
        XCTAssertTrue(delegate.isPinnedToTop)
        host.rootView.openSettings()
        XCTAssertNotNil(delegate.settingsWindowController)
    }
}
