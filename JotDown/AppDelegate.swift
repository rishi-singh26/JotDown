//
//  AppDelegate.swift
//  JotDown
//
//  Created by Rishi Singh on 19/06/25.
//

import Cocoa
import SwiftUI
import KeyboardShortcuts
import Sparkle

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
    
    var statusItem: NSStatusItem!
    var popover: NSPopover!
    
    var settingsWindowController: SettingsWindowController?
    
    var jotDownWindowController: NSWindowController?
    var isPinnedToTop = false // Track JotDown window pinned state
    
    var updaterController: SPUStandardUpdaterController?
    
    /// Replaced by tests to observe when windows ask for focus
    var activateApp: @MainActor () -> Void = { NSApp.activate(ignoringOtherApps: true) }
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        updaterController = SPUStandardUpdaterController(
            startingUpdater: !AppEnvironment.isTesting,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )

        // print("🚀 App did finish launching - AppDelegate working!")
        
        // Hide dock icon (this is crucial for menu bar apps)
        NSApp.setActivationPolicy(.accessory)
        
        // The status item and popover must exist before a hotkey can use them
        setupStatusItem()
        setupPopover()
        
        // Setup keyboard shortcut
        setupKeyboardShortcuts()
    }
    
    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool {
        return false
    }
    
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        return false
    }
    
    @objc func quitApp() {
        // print("👋 Quit app triggered")
        NSApp.terminate(nil)
    }
    
    func checkForUpdates(_ sender: Any) {
        updaterController?.checkForUpdates(sender)
    }
}

// MARK: - Popover management
extension AppDelegate {
    private func setupStatusItem() {
        // print("📍 Setting up status item...")
        
        // Create status bar item
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        guard let button = statusItem.button else {
            // print("❌ Failed to create status item button")
            return
        }
        
        // print("✅ Status item button created")
        
        // Configure button appearance
        button.image = NSImage(systemSymbolName: "note.text", accessibilityDescription: AppConstants.appName)
        button.action = #selector(togglePopover)
        button.target = self
        
        // Make sure it's visible
        statusItem.isVisible = true
        
        // print("🎯 Status item configured and visible")
        // print("📏 Button frame: \(button.frame)")
    }
    
    private func setupPopover() {
        // print("🎨 Setting up popover...")
        
        // Create popover with SwiftUI content
        popover = NSPopover()
        popover.contentSize = NSSize(width: AppConstants.width, height: AppConstants.height)
        popover.behavior = .transient
        popover.animates = true
        
        let quickPadView = QuickPadView(
            onQuit: { [weak self] in
                self?.quitApp()
            },
            openSettings: { [weak self] in
                self?.openSettingsWindow()
            }
        )
        
        popover.contentViewController = NSHostingController(rootView: quickPadView)
        // print("✅ Popover configured")
    }
    
    @objc func togglePopover() {
        // print("🖱️ Toggle popover called")
        
        guard let button = statusItem.button else {
            // print("❌ No status item button for popover")
            return
        }
        
        if popover.isShown {
            // print("📤 Closing popover")
            popover.performClose(nil)
        } else {
            // print("📥 Opening popover")
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}

// MARK: - JotDown Window
extension AppDelegate {
    @objc func openJotDownWindow() {
        // print("📝 Opening QuickPad Window...")
        
        if jotDownWindowController == nil {
            let quickPadView = QuickPadView(
                onQuit: { [weak self] in
                    self?.quitApp()
                },
                openSettings: { [weak self] in
                    self?.openSettingsWindow()
                },
                togglePin: { [weak self] in
                    self?.togglePinToTop()
                },
                isWindow: true,
            )
            
            let hostingController = NSHostingController(rootView: quickPadView)
            let window = NSWindow(
                contentViewController: hostingController
            )
            window.title = AppConstants.appName
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.minSize = NSSize(width: AppConstants.width, height: AppConstants.height)
            window.isReleasedWhenClosed = false
            
            // Make window translucent START
            window.isOpaque = false
            window.backgroundColor = .clear
            
            // Add NSVisualEffectView for translucency
            let visualEffectView = NSVisualEffectView()
            visualEffectView.blendingMode = .behindWindow
            visualEffectView.material = .sidebar   // You can also try .underWindowBackground, .sidebar, .menu, etc.
            visualEffectView.state = .active
            
            // Add border around the no title window START
            visualEffectView.wantsLayer = true
            visualEffectView.layer?.borderWidth = 1
            visualEffectView.layer?.borderColor = NSColor.gray.withAlphaComponent(0.5).cgColor
            visualEffectView.layer?.cornerRadius = 12
            // Add border around the no title window END
            
            // Embed SwiftUI content inside visualEffectView
            visualEffectView.translatesAutoresizingMaskIntoConstraints = false
            visualEffectView.addSubview(hostingController.view)
            
            hostingController.view.translatesAutoresizingMaskIntoConstraints = false
            
            NSLayoutConstraint.activate([
                hostingController.view.leadingAnchor.constraint(equalTo: visualEffectView.leadingAnchor),
                hostingController.view.trailingAnchor.constraint(equalTo: visualEffectView.trailingAnchor),
                hostingController.view.topAnchor.constraint(equalTo: visualEffectView.topAnchor),
                hostingController.view.bottomAnchor.constraint(equalTo: visualEffectView.bottomAnchor)
            ])
            
            window.contentView = visualEffectView
            // Make window translucent END
            
            // Restore the saved size and position, or fall back to the default
            window.setContentSize(NSSize(width: AppConstants.width, height: AppConstants.height))
            window.center()
            window.setFrameUsingName(AppEnvironment.windowAutosaveName)
            window.setFrameAutosaveName(AppEnvironment.windowAutosaveName)
            
            jotDownWindowController = NSWindowController(window: window)
            jotDownWindowController?.shouldCascadeWindows = false
            
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(jotDownWindowWillClose(_:)),
                name: NSWindow.willCloseNotification,
                object: window
            )
            
            // Show app in dock when settings window opens
            showInDock()
        }
        
        jotDownWindowController?.showWindow(nil)
        bringToFront(jotDownWindowController?.window)
    }
    
    @objc func jotDownWindowWillClose(_ notification: Notification) {
        // print("🛑 QuickPad Window will close - cleaning up...")
        if let window = jotDownWindowController?.window {
            window.saveFrame(usingName: AppEnvironment.windowAutosaveName)
            window.setFrameAutosaveName("") // free the name for the next window
        }
        // The next window starts unpinned
        isPinnedToTop = false
        
        NotificationCenter.default.removeObserver(
            self,
            name: NSWindow.willCloseNotification,
            object: jotDownWindowController?.window
        )
        
        // Only hide if Settings window is not open
        if settingsWindowController == nil {
            hideFromDock()
        }
        
        jotDownWindowController = nil
    }
    
    @objc func togglePinToTop() {
        guard let window = self.jotDownWindowController?.window else { return }
        self.isPinnedToTop.toggle()
        
        if self.isPinnedToTop {
            window.level = .floating
            // print("📌 Window pinned to top")
        } else {
            window.level = .normal
            // print("📍 Window unpinned")
        }
    }
}

// MARK: - Settings Window management
extension AppDelegate {
    @objc func openSettingsWindow() {
        // print("⚙️ Opening Settings Window...")
        
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController()
            
            // Set up window close notification
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(settingsWindowWillClose(_:)),
                name: NSWindow.willCloseNotification,
                object: settingsWindowController?.window
            )
        }
        
        // Show app in dock when settings window opens
        showInDock()
        
        settingsWindowController?.showWindow(nil)
        bringToFront(settingsWindowController?.window)
    }
    
    @objc func settingsWindowWillClose(_ notification: Notification) {
        // print("🛑 Settings Window will close - hiding from dock...")
        
        // Remove observer
        NotificationCenter.default.removeObserver(
            self,
            name: NSWindow.willCloseNotification,
            object: settingsWindowController?.window
        )
        
        // Only hide if JotDown window is not open
        if jotDownWindowController == nil {
            hideFromDock()
        }
        
        // Clean up the window controller
        settingsWindowController = nil
    }
}

// MARK: - Dock Visibility Management
extension AppDelegate {
    /// Puts the window above other apps and gives it keyboard focus
    private func bringToFront(_ window: NSWindow?) {
        guard let window else { return }
        activateApp()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        
        // macOS can ignore activation requested while the app is still becoming a Dock app
        DispatchQueue.main.async { [self] in
            guard window.isVisible else { return }
            activateApp()
            window.makeKeyAndOrderFront(nil)
        }
    }
    
    private func showInDock() {
        // print("🔍 Showing app in dock...")
        NSApp.setActivationPolicy(.regular)
    }
    
    private func hideFromDock() {
        // print("👻 Hiding app from dock...")
        NSApp.setActivationPolicy(.accessory)
    }
    
    private func setupKeyboardShortcuts() {
        // Create the main menu
        let mainMenu = NSMenu()
        
        // App menu
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu
        
        // Add Settings item (Command + ,)
        let settingsItem = NSMenuItem(title: "Preferences", action: #selector(openSettingsWindow), keyEquivalent: ",")
        settingsItem.target = self
        appMenu.addItem(settingsItem)
        
        appMenu.addItem(NSMenuItem.separator())
        
        // Add Quit item (Command + Q)
        let quitItem = NSMenuItem(title: "Quit \(AppConstants.appName)", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        appMenu.addItem(quitItem)
        
        // Add Edit menu with standard shortcuts
        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "Edit")
        editMenuItem.submenu = editMenu
        
        // Standard edit menu items
        editMenu.addItem(NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z"))
        editMenu.addItem(NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "Z"))
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        editMenu.addItem(NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        editMenu.addItem(NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        
        // Add Window menu
        let windowMenuItem = NSMenuItem()
        mainMenu.addItem(windowMenuItem)
        let windowMenu = NSMenu(title: "Window")
        windowMenuItem.submenu = windowMenu
        
        // Standard window menu items
        windowMenu.addItem(NSMenuItem(title: "Minimize", action: #selector(NSWindow.miniaturize(_:)), keyEquivalent: "m"))
        windowMenu.addItem(NSMenuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        windowMenu.addItem(NSMenuItem.separator())
        
        // Custom window menu items for your app
        let openJotDownWindowItem = NSMenuItem(title: "Open \(AppConstants.appName) Window", action: #selector(openJotDownWindow), keyEquivalent: "")
        openJotDownWindowItem.target = self
        openJotDownWindowItem.setShortcut(for: .toggleJotDownWindow)
        windowMenu.addItem(openJotDownWindowItem)
        
        windowMenu.addItem(NSMenuItem.separator())
        let pinJotDownToTop = NSMenuItem(title: "Pin/Unpin JotDown Window to Top", action: #selector(togglePinToTop), keyEquivalent: "p")
        pinJotDownToTop.target = self
        windowMenu.addItem(pinJotDownToTop)
        
        // Tell NSApp to manage this as the window menu (enables automatic window list)
        NSApp.windowsMenu = windowMenu
        
        NSApp.mainMenu = mainMenu
        
        // Your existing keyboard shortcuts code...
        KeyboardShortcuts.onKeyUp(for: .toggleMenuBarPopup) { [self] in
            togglePopover()
        }
        
        KeyboardShortcuts.onKeyUp(for: .toggleJotDownWindow) { [self] in
            openJotDownWindow()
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
