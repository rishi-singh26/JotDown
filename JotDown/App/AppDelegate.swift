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
    private let presenter = WindowPresenter()
    
    private var statusItemController: StatusItemController?
    private(set) var settingsWindowController: SettingsWindowController?
    private(set) var jotDownWindowController: NoteWindowController?
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        container.updater.start()
        
        // Hide dock icon (this is crucial for menu bar apps)
        NSApp.setActivationPolicy(.accessory)
        
        // The status item and popover must exist before a hotkey can use them
        statusItemController = StatusItemController(
            content: NSHostingController(rootView: makeEditorView(isWindow: false))
        )
        
        MainMenuBuilder.install(for: self)
        HotKeys.register(
            togglePopover: { [weak self] in self?.togglePopover() },
            openWindow: { [weak self] in self?.openJotDownWindow() }
        )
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
    
    private func makeEditorView(isWindow: Bool) -> QuickPadView {
        QuickPadView(
            settings: container.settings,
            model: container.editor,
            onQuit: { [weak self] in self?.quitApp() },
            openSettings: { [weak self] in self?.openSettingsWindow() },
            togglePin: { [weak self] in self?.togglePinToTop() },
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
            jotDownWindowController = NoteWindowController(
                content: NSHostingController(rootView: makeEditorView(isWindow: true)),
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
                onClose: { [weak self] in self?.settingsWindowDidClose() }
            )
        }
        
        presenter.showInDock()
        settingsWindowController?.showWindow(nil)
        presenter.bringToFront(settingsWindowController?.window)
    }
    
    private func settingsWindowDidClose() {
        settingsWindowController = nil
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
        if jotDownWindowController == nil && settingsWindowController == nil {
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
