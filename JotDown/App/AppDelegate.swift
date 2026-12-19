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
class AppDelegate: NSObject, NSApplicationDelegate {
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
    private let presenter = WindowPresenter()
    
    private var statusItemController: StatusItemController?
    private(set) var settingsWindowController: SettingsWindowController?
    private(set) var jotDownWindowController: NoteWindowController?
    private(set) var welcomeWindowController: WelcomeWindowController?
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        container.updater.start()
        
        // Hide dock icon (this is crucial for menu bar apps)
        NSApp.setActivationPolicy(.accessory)
        
        // The status item and popover must exist before a hotkey can use them
        statusItemController = StatusItemController(
            content: NSHostingController(rootView: makeEditorView(isWindow: false, pin: PinState()))
        )
        
        container.editor.openDestinationSettings = { [weak self] focus in self?.showDestinationSettings(focus: focus) }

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
            presenter.showInDock()
        }
        
        jotDownWindowController?.showWindow(nil)
        presenter.bringToFront(jotDownWindowController?.window)
    }
    
    @objc func togglePinToTop() {
        jotDownWindowController?.togglePinToTop()
    }
    
    private func jotDownWindowDidClose() {
        jotDownWindowController = nil
        hideFromDockIfNoWindows()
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
        
        presenter.showInDock()
        settingsWindowController?.showWindow(nil)
        presenter.bringToFront(settingsWindowController?.window)
    }
    
    /// Opens the settings where a problem can be fixed, with the row which needs attention marked
    func showDestinationSettings(focus: String?) {
        container.settingsNavigator.show(.destination, focus: focus)
        openSettingsWindow()
    }

    private func settingsWindowDidClose() {
        container.settingsNavigator.reset()
        settingsWindowController = nil
        hideFromDockIfNoWindows()
    }
}

// MARK: - Welcome Window
extension AppDelegate {
    func openWelcomeWindow() {
        if welcomeWindowController == nil {
            welcomeWindowController = WelcomeWindowController(settings: container.appleNotesSettings, onClose: { [weak self] in self?.welcomeWindowDidClose() })
            presenter.showInDock()
        }
        welcomeWindowController?.showWindow(nil)
        presenter.bringToFront(welcomeWindowController?.window)
    }
    
    private func welcomeWindowDidClose() {
        // Closing it any way counts, so it is never shown twice
        OnboardingState(defaults: AppEnvironment.defaults).isCompleted = true
        welcomeWindowController = nil
        hideFromDockIfNoWindows()
    }
}

// MARK: - Focus and Dock
extension AppDelegate {
    var activateApp: @MainActor () -> Void {
        get { presenter.activateApp }
        set { presenter.activateApp = newValue }
    }
    
    private func hideFromDockIfNoWindows() {
        if jotDownWindowController == nil && settingsWindowController == nil && welcomeWindowController == nil {
            presenter.hideFromDock()
        }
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
