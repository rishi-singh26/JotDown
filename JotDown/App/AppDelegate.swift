//
//  AppDelegate.swift
//  JotDown
//
//  Created by Rishi Singh on 19/06/25.
//

import Cocoa
import SwiftUI

@main
@MainActor
class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate // held weakly by NSApplication
        withExtendedLifetime(delegate) {
            app.run()
        }
    }
    
    private let container = AppContainer()
    var settingsNavigator: SettingsNavigator { container.settingsNavigator }
    var editor: NoteEditorModel { container.editor }
    var settings: SettingsStore { container.settings }
    private let presenter = WindowPresenter()
    var helpActions = HelpActions()
    
    private var statusItemController: StatusItemController?
    private(set) var settingsWindowController: SettingsWindowController?
    private(set) var jotDownWindowController: NoteWindowController?
    private(set) var welcomeWindowController: WelcomeWindowController?
    private(set) var aboutWindowController: AboutWindowController?
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        container.updater.start()
        
        // Hide dock icon (this is crucial for menu bar apps)
        NSApp.setActivationPolicy(.accessory)
        
        // The status item and popover must exist before a hotkey can use them
        statusItemController = StatusItemController(
            content: NSHostingController(rootView: makeEditorView(isWindow: false, pin: PinState())),
            size: { [weak self] in self?.container.settings.popupSize.size ?? PopupSize.standard.size },
            onShow: { [weak self] in self?.container.editor.repeatBanner() }
        )
        
        container.editor.openDestinationSettings = { [weak self] focus in self?.showDestinationSettings(focus: focus) }

        container.editor.isEditorVisible = { [weak self] in
            self?.statusItemController?.popover.isShown == true || (NSApp.isActive && Self.isEditor(NSApp.keyWindow))
        }

        MainMenuBuilder.install(for: self)
        HotKeys.register(
            togglePopover: { [weak self] in self?.togglePopover() },
            openWindow: { [weak self] in self?.openJotDownWindow() }
        )
        
        if OnboardingState(defaults: AppEnvironment.defaults).shouldShow() {
            openWelcomeWindow()
        }
    }
    
    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool {
        return false
    }
    
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        return false
    }
    
    @objc func quitApp() {
        NSApp.terminate(nil)
    }
    
    @objc func copyNote() {
        container.editor.copyNote()
    }

    /// ⌘S. Works on an empty note too, where the editor says there is nothing to send
    @objc func sendNote() {
        // Text still being composed (input method) belongs to the note
        NSApp.sendAction(#selector(NoteNSTextView.commitComposition), to: nil, from: nil)
        let editor = container.editor
        Task { await editor.save() }
    }

    /// ⌘S belongs to the editor: with Settings, About or Welcome in front it must not send the draft
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        guard menuItem.action == #selector(sendNote) else { return true }
        return Self.isEditor(NSApp.keyWindow)
    }

    static func isEditor(_ window: NSWindow?) -> Bool {
        window?.contentView?.firstDescendant(ofType: NoteNSTextView.self) != nil
    }

    @objc func clearDraft() {
        container.editor.requestClearDraft()
    }

    @objc func checkForUpdates() {
        container.updater.checkForUpdates()
    }

    private func makeEditorView(isWindow: Bool, pin: PinState) -> QuickPadView {
        QuickPadView(
            settings: container.settings,
            model: container.editor,
            pin: pin,
            actions: EditorActions(
                openWindow: { [weak self] in
                    self?.openJotDownWindow()
                    self?.statusItemController?.closePopover()
                },
                showPopup: { [weak self] in self?.statusItemController?.showPopover() },
                togglePin: { [weak self] in self?.togglePinToTop() },
                openSettings: { [weak self] in self?.openSettingsWindow() },
                openAbout: { [weak self] in self?.openAboutWindow() },
                openWelcome: { [weak self] in
                    self?.openWelcomeWindow()
                    self?.statusItemController?.closePopover()
                },
                checkForUpdates: { [weak self] in self?.checkForUpdates() },
                quit: { [weak self] in self?.quitApp() }
            ),
            isWindow: isWindow
        )
    }
}

// MARK: - Popover
extension AppDelegate {
    var statusItem: NSStatusItem! { statusItemController?.statusItem }
    var popover: NSPopover! { statusItemController?.popover }
    
    func togglePopover() {
        statusItemController?.togglePopover()
    }
}

// MARK: - JotDown Window
extension AppDelegate {
    var isPinnedToTop: Bool { jotDownWindowController?.isPinnedToTop ?? false }
    
    @objc func openJotDownWindow() {
        if jotDownWindowController == nil {
            let pin = PinState()
            jotDownWindowController = NoteWindowController(
                content: NSHostingController(rootView: makeEditorView(isWindow: true, pin: pin)),
                pin: pin,
                onClose: { [weak self] in self?.jotDownWindowDidClose() }
            )
        }
        
        if let controller = jotDownWindowController { presenter.show(controller) }
    }
    
    @objc func togglePinToTop() {
        jotDownWindowController?.togglePinToTop()
    }
    
    private func jotDownWindowDidClose() {
        jotDownWindowController = nil
    }
}

// MARK: - Settings Window
extension AppDelegate {
    @objc func openSettingsWindow() {
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController(
                settings: container.settings,
                destinations: container.destinations,
                updater: container.updater,
                navigator: container.settingsNavigator,
                showWelcome: { [weak self] in self?.openWelcomeWindow() },
                onClose: { [weak self] in self?.settingsWindowDidClose() }
            )
        }
        
        if let controller = settingsWindowController { presenter.show(controller) }
    }
    
    /// Opens the settings page where a problem can be fixed, with the row which needs attention marked
    func showDestinationSettings(focus: String?) {
        container.settingsNavigator.show(SettingsPane.page(forRow: focus), focus: focus)
        openSettingsWindow()
    }

    private func settingsWindowDidClose() {
        container.settingsNavigator.reset()
        settingsWindowController = nil
    }
}

// MARK: - About Window
extension AppDelegate {
    @objc func openAboutWindow() {
        if aboutWindowController == nil {
            aboutWindowController = AboutWindowController(onClose: { [weak self] in self?.aboutWindowDidClose() })
        }

        if let controller = aboutWindowController { presenter.show(controller) }
    }

    private func aboutWindowDidClose() {
        aboutWindowController = nil
    }
}

// MARK: - Welcome Window
extension AppDelegate {
    @objc func openWelcomeWindow() {
        if welcomeWindowController == nil {
            welcomeWindowController = WelcomeWindowController(
                model: WelcomeModel(destination: container.appleNotes),
                onFinish: { [weak self] in self?.welcomeDidFinish() },
                onClose: { [weak self] in self?.welcomeWindowDidClose() }
            )
        }
        if let controller = welcomeWindowController { presenter.show(controller) }
    }
    
    /// "Get Started" leaves the user in the editor. The popup opens a moment later: closing the last window
    /// takes the app out of the Dock, which can activate another app and would close the popup again
    private func welcomeDidFinish() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.statusItemController?.showPopover()
        }
    }

    private func welcomeWindowDidClose() {
        // Closing it any way counts, so it is never shown twice
        OnboardingState(defaults: AppEnvironment.defaults).isCompleted = true
        welcomeWindowController = nil
    }
}

// MARK: - Help
extension AppDelegate {
    @objc func openWebsite() {
        helpActions.openWebsite()
    }

    @objc func openPrivacyPolicy() {
        helpActions.openPrivacyPolicy()
    }

    @objc func reportIssue() {
        helpActions.reportIssue()
    }
}

// MARK: - Focus and Dock
extension AppDelegate {
    var activateApp: @MainActor () -> Void {
        get { presenter.activateApp }
        set { presenter.activateApp = newValue }
    }
}

// MARK: - App Configuration
extension AppDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }
    
    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        return true
    }
}
