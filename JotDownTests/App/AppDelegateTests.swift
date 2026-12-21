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
        delegate.aboutWindowController?.window?.close()
        closeWelcome()
    }

    /// Closing the welcome marks it as seen, which the next test run must not inherit
    private func closeWelcome() {
        guard let window = delegate.welcomeWindowController?.window else { return }
        window.close()
        AppEnvironment.defaults.removeObject(forKey: AppConstants.Keys.onboardingCompleted)
    }

    private var menuItems: [NSMenuItem] {
        (NSApp.mainMenu?.items ?? []).flatMap { $0.submenu?.items ?? [] }
    }

    private func item(titled title: String) throws -> NSMenuItem {
        try XCTUnwrap(menuItems.first { $0.title == title }, "No menu item \(title)")
    }

    // MARK: - Menu shortcuts
    /// The editor's ⋯ menu only shows these keys, so the main menu is the one place which handles them
    func testNoteShortcutsLiveInTheMainMenu() throws {
        let copy = try item(titled: "Copy Note")
        XCTAssertEqual(copy.keyEquivalent, "c")
        XCTAssertEqual(copy.keyEquivalentModifierMask, [.command, .shift])
        XCTAssertTrue(copy.target === delegate)

        let clear = try item(titled: "Clear Draft…")
        XCTAssertEqual(clear.keyEquivalent, "\u{8}")
        XCTAssertEqual(clear.keyEquivalentModifierMask, [.command, .shift])
        XCTAssertTrue(clear.target === delegate)
    }

    func testEachKeyEquivalentBelongsToOneMenuItem() {
        let keyed = menuItems.filter { !$0.keyEquivalent.isEmpty }
        // The system adds items of its own, such as Emoji & Symbols, which can show up twice
        var owners: [String: Set<String>] = [:]
        for menuItem in keyed {
            owners["\(menuItem.keyEquivalentModifierMask.rawValue)-\(menuItem.keyEquivalent)", default: []].insert(menuItem.title)
        }
        let shared = owners.filter { $0.value.count > 1 }
        XCTAssertTrue(shared.isEmpty, "A key is used by two menu items: \(shared)")
    }

    // MARK: - VoiceOver
    func testSendNoteIsInTheMainMenuWithCommandS() throws {
        let send = try item(titled: "Send Note")
        XCTAssertEqual(send.keyEquivalent, "s")
        XCTAssertEqual(send.keyEquivalentModifierMask, [.command])
        XCTAssertEqual(send.action, #selector(AppDelegate.sendNote))
        XCTAssertTrue(send.target === delegate)
    }

    func testTheSettingsItemIsCalledSettings() throws {
        let settings = try item(titled: "Settings…")
        XCTAssertEqual(settings.keyEquivalent, ",")
        XCTAssertNil(menuItems.first { $0.title == "Preferences" })
    }

    func testTheAppMenuIsNamedAfterTheApp() {
        XCTAssertEqual(NSApp.mainMenu?.items.first?.submenu?.title, AppConstants.appName)
    }

    func testTheStatusItemHasANameAndHelpForVoiceOver() {
        let button = delegate.statusItem.button
        XCTAssertEqual(button?.accessibilityLabel(), AccessibilityText.statusItemLabel)
        XCTAssertEqual(button?.accessibilityHelp(), AccessibilityText.statusItemHelp)
    }

    func testThePopupAndTheWindowHaveNames() {
        XCTAssertEqual(delegate.popover.contentViewController?.view.accessibilityLabel(), "JotDown popup")
        delegate.openJotDownWindow()
        let label = delegate.jotDownWindowController?.window?.contentView?.subviews.first?.accessibilityLabel()
        XCTAssertEqual(label, "JotDown window")
    }

    /// Windows are not brought to the front here, as that activates the app and upsets tests which watch for it
    func testOnlyAWindowWithTheEditorCountsAsTheEditor() {
        func window(with view: NSView) -> NSWindow {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: [.titled], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = view
            return window
        }
        let withEditor = window(with: NoteNSTextView(frame: NSRect(x: 0, y: 0, width: 100, height: 50)))
        let nested = NSView()
        nested.addSubview(NoteNSTextView(frame: .zero))
        let withNestedEditor = window(with: nested)
        let without = window(with: NSView())

        XCTAssertTrue(AppDelegate.isEditor(withEditor))
        XCTAssertTrue(AppDelegate.isEditor(withNestedEditor))
        XCTAssertFalse(AppDelegate.isEditor(without), "Settings, About and Welcome must not send the draft")
        XCTAssertFalse(AppDelegate.isEditor(nil))
    }

    func testOtherMenuItemsStayEnabled() throws {
        XCTAssertTrue(delegate.validateMenuItem(try item(titled: "Copy Note")))
    }

    func testSendNoteOnAnEmptyNoteChangesNothing() {
        delegate.settings.noteText = ""
        delegate.sendNote()
        XCTAssertEqual(delegate.settings.noteText, "")
    }

    // MARK: - Launch
    func testStatusItemAndPopoverAreReady() {
        XCTAssertNotNil(delegate.statusItem.button?.image)
        XCTAssertEqual(delegate.popover.behavior, .transient)
        XCTAssertNotNil(delegate.popover.contentViewController)
    }

    func testThePopoverOpensWithTheSizeChosenInTheSettings() async throws {
        let screen = try XCTUnwrap(NSScreen.main).visibleFrame
        defer {
            delegate.popover.close()
            delegate.settings.resetPopupSize()
        }

        // A popover which is still closing would be closed by the toggle instead of opened
        try await closePopover()
        delegate.settings.resetPopupSize()
        delegate.togglePopover()
        XCTAssertEqual(delegate.popover.contentSize, PopupSize.fitted(PopupSize.standard.size, in: screen), "Nothing chosen")

        try await closePopover()
        delegate.settings.popupSize = PopupSize(width: .compact, height: .short)
        delegate.togglePopover()
        XCTAssertEqual(
            delegate.popover.contentSize,
            PopupSize.fitted(PopupSize(width: .compact, height: .short).size, in: screen),
            "The choice made in the settings"
        )
    }

    /// Closes the popover and waits until it is no longer shown; skips where it never closes
    private func closePopover() async throws {
        delegate.popover.close()
        for _ in 0..<40 where delegate.popover.isShown {
            try await Task.sleep(for: .milliseconds(100))
        }
        try XCTSkipIf(delegate.popover.isShown, "the popover did not close")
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

    func testPinStateFollowsTheWindow() throws {
        delegate.openJotDownWindow()
        let pin = try XCTUnwrap(delegate.jotDownWindowController?.pin)
        XCTAssertFalse(pin.isPinned)
        delegate.togglePinToTop()
        XCTAssertTrue(pin.isPinned)
    }

    func testPinWithoutAWindowDoesNothing() {
        delegate.togglePinToTop()
        XCTAssertFalse(delegate.isPinnedToTop)
    }

    func testWindowFrameIsSavedAndRestored() throws {
        delegate.openJotDownWindow()
        let window = try XCTUnwrap(delegate.jotDownWindowController?.window)
        // Inside the screen the window is on: with several displays a frame placed by hand may belong to another
        // one than the system restores it to
        let area = (window.screen ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        window.setFrame(NSRect(x: area.minX + 120, y: area.minY + 140, width: 720, height: 520), display: true)
        let frame = window.frame
        window.close()

        XCTAssertNotNil(UserDefaults.standard.string(forKey: frameKey))
        delegate.openJotDownWindow()
        XCTAssertEqual(delegate.jotDownWindowController?.window?.frame, frame)
    }

    // MARK: - Settings pages
    func testAMissingPermissionOpensThePermissionsPage() {
        delegate.showDestinationSettings(focus: AutomationTarget.notes.rawValue)

        XCTAssertNotNil(delegate.settingsWindowController?.window)
        XCTAssertEqual(delegate.settingsNavigator.pane, .permissions)
        XCTAssertEqual(delegate.settingsNavigator.focus, AutomationTarget.notes.rawValue)
    }

    func testAMissingShortcutOpensTheSavingPage() {
        delegate.openSettingsWindow()
        let controller = delegate.settingsWindowController
        delegate.settingsNavigator.show(.about)

        delegate.showDestinationSettings(focus: AppleNotesDestination.shortcutFocus)

        XCTAssertTrue(delegate.settingsWindowController === controller, "The open window is reused")
        XCTAssertEqual(delegate.settingsNavigator.pane, .saving)
        XCTAssertEqual(delegate.settingsNavigator.focus, AppleNotesDestination.shortcutFocus)
    }

    func testOpeningSettingsFromTheMenuLeavesThePageAlone() {
        delegate.settingsNavigator.show(.about)

        delegate.openSettingsWindow()

        XCTAssertEqual(delegate.settingsNavigator.pane, .about)
    }

    func testClosingTheSettingsStartsOverOnTheFirstPage() {
        delegate.showDestinationSettings(focus: AutomationTarget.shortcutsEvents.rawValue)

        delegate.settingsWindowController?.window?.close()

        XCTAssertNil(delegate.settingsWindowController)
        XCTAssertEqual(delegate.settingsNavigator.pane, .general)
        XCTAssertNil(delegate.settingsNavigator.focus)
    }

    func testTheEditorOpensTheSettingsThroughTheApp() {
        delegate.editor.openDestinationSettings(AppleNotesDestination.shortcutFocus)

        XCTAssertEqual(delegate.settingsNavigator.pane, .saving)
        XCTAssertEqual(delegate.settingsNavigator.focus, AppleNotesDestination.shortcutFocus)
        XCTAssertNotNil(delegate.settingsWindowController)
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

        host.rootView.actions.openSettings()

        XCTAssertNotNil(delegate.settingsWindowController)
    }

    func testWindowCanPinAndOpenSettings() throws {
        delegate.openJotDownWindow()
        let content = try XCTUnwrap(delegate.jotDownWindowController?.window?.contentView)
        let host = try XCTUnwrap(content.subviews.compactMap { $0 as? NSHostingView<QuickPadView> }.first)

        XCTAssertTrue(host.rootView.isWindow)
        host.rootView.actions.togglePin()
        XCTAssertTrue(delegate.isPinnedToTop)
        host.rootView.actions.openSettings()
        XCTAssertNotNil(delegate.settingsWindowController)
    }

    // MARK: - About window
    func testTheAppMenuStartsWithAbout() throws {
        let appMenu = try XCTUnwrap(NSApp.mainMenu?.items.first?.submenu)
        let about = try XCTUnwrap(appMenu.items.first)

        XCTAssertEqual(about.title, "About JotDown")
        XCTAssertEqual(about.action, #selector(AppDelegate.openAboutWindow))
        XCTAssertTrue(about.target === delegate)
    }

    func testCheckForUpdatesSitsRightBelowAbout() throws {
        let appMenu = try XCTUnwrap(NSApp.mainMenu?.items.first?.submenu)
        let updates = appMenu.items[1]

        XCTAssertEqual(updates.title, "Check for Updates…")
        XCTAssertEqual(updates.action, #selector(AppDelegate.checkForUpdates))
        XCTAssertTrue(updates.target === delegate)
        XCTAssertTrue(appMenu.items[2].isSeparatorItem)
    }

    func testAboutOpensOnceAndCloses() throws {
        delegate.openAboutWindow()
        let window = try XCTUnwrap(delegate.aboutWindowController?.window)
        delegate.openAboutWindow()

        XCTAssertIdentical(delegate.aboutWindowController?.window, window)
        XCTAssertTrue(window.isVisible)
        XCTAssertEqual(window.title, "About JotDown")

        window.close()
        XCTAssertNil(delegate.aboutWindowController)
    }

    func testAboutCanBeOpenedAgainAfterItWasClosed() throws {
        delegate.openAboutWindow()
        delegate.aboutWindowController?.window?.close()

        delegate.openAboutWindow()

        XCTAssertTrue(try XCTUnwrap(delegate.aboutWindowController?.window).isVisible)
    }

    func testTheDockIconStaysWhileAboutIsOpen() {
        delegate.openAboutWindow()
        delegate.openSettingsWindow()
        XCTAssertEqual(NSApp.activationPolicy(), .regular)

        delegate.settingsWindowController?.window?.close()
        XCTAssertEqual(NSApp.activationPolicy(), .regular, "About is still open")

        delegate.aboutWindowController?.window?.close()
        XCTAssertEqual(NSApp.activationPolicy(), .accessory)
    }

    func testPopoverCanOpenAbout() throws {
        let host = try XCTUnwrap(delegate.popover.contentViewController as? NSHostingController<QuickPadView>)

        host.rootView.actions.openAbout()

        XCTAssertNotNil(delegate.aboutWindowController)
    }

    func testWindowCanOpenAbout() throws {
        delegate.openJotDownWindow()
        let content = try XCTUnwrap(delegate.jotDownWindowController?.window?.contentView)
        let host = try XCTUnwrap(content.subviews.compactMap { $0 as? NSHostingView<QuickPadView> }.first)

        host.rootView.actions.openAbout()

        XCTAssertNotNil(delegate.aboutWindowController)
    }

    // MARK: - Help and the welcome guide
    func testTheHelpMenuIsLastAndSearchable() throws {
        let help = try XCTUnwrap(NSApp.mainMenu?.items.last?.submenu)

        XCTAssertIdentical(NSApp.helpMenu, help)
        XCTAssertEqual(
            help.items.filter { !$0.isSeparatorItem }.map(\.title),
            ["Welcome Guide", "JotDown Website", "Privacy Policy", "Report an Issue…"]
        )
        XCTAssertTrue(help.items.filter { !$0.isSeparatorItem }.allSatisfy { $0.target === delegate })
    }

    func testTheWelcomeGuideOpensOnce() throws {
        delegate.openWelcomeWindow()
        let window = try XCTUnwrap(delegate.welcomeWindowController?.window)
        delegate.openWelcomeWindow()

        XCTAssertIdentical(delegate.welcomeWindowController?.window, window)
        closeWelcome()
        XCTAssertNil(delegate.welcomeWindowController)
    }

    func testGetStartedClosesTheGuideAndOpensThePopup() async throws {
        defer {
            delegate.popover.close()
            AppEnvironment.defaults.removeObject(forKey: AppConstants.Keys.onboardingCompleted)
        }
        try await closePopover()
        delegate.openWelcomeWindow()
        let host = try XCTUnwrap(delegate.welcomeWindowController?.window?.contentViewController as? NSHostingController<WelcomeView>)

        host.rootView.getStarted()
        XCTAssertNil(delegate.welcomeWindowController)
        try await Task.sleep(for: .seconds(1))

        XCTAssertTrue(delegate.popover.isShown, "It stays open after the app has left the Dock")
    }

    func testOpeningThePopupRepeatsTheBanner() async throws {
        delegate.settings.noteText = "draft"
        defer {
            delegate.editor.dismissBanner()
            delegate.settings.noteText = ""
            delegate.popover.close()
        }
        try await closePopover()
        delegate.editor.requestClearDraft()
        let first = try XCTUnwrap(delegate.editor.banner?.id)

        delegate.togglePopover()
        try await Task.sleep(for: .seconds(1))

        XCTAssertNotEqual(delegate.editor.banner?.id, first)
    }

    func testTheEditorMenuCanOpenTheWelcomeGuide() throws {
        let host = try XCTUnwrap(delegate.popover.contentViewController as? NSHostingController<QuickPadView>)

        host.rootView.actions.openWelcome()

        XCTAssertNotNil(delegate.welcomeWindowController)
    }
}
