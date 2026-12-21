//
//  MainMenuBuilder.swift
//  JotDown
//

import AppKit
import KeyboardShortcuts

/// The menus which give the app its keyboard shortcuts
@MainActor
enum MainMenuBuilder {
    static func install(for delegate: AppDelegate) {
        let mainMenu = NSMenu()

        // App menu
        let appMenu = addSubmenu(to: mainMenu, title: AppConstants.appName)
        let aboutItem = NSMenuItem(title: "About \(AppConstants.appName)", action: #selector(AppDelegate.openAboutWindow), keyEquivalent: "")
        aboutItem.target = delegate
        appMenu.addItem(aboutItem)
        let updatesItem = NSMenuItem(title: "Check for Updates…", action: #selector(AppDelegate.checkForUpdates), keyEquivalent: "")
        updatesItem.target = delegate
        appMenu.addItem(updatesItem)
        appMenu.addItem(NSMenuItem.separator())
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(AppDelegate.openSettingsWindow), keyEquivalent: ",")
        settingsItem.target = delegate
        appMenu.addItem(settingsItem)
        appMenu.addItem(NSMenuItem.separator())
        let quitItem = NSMenuItem(title: "Quit \(AppConstants.appName)", action: #selector(AppDelegate.quitApp), keyEquivalent: "q")
        quitItem.target = delegate
        appMenu.addItem(quitItem)

        // Edit menu with standard shortcuts
        let editMenu = addSubmenu(to: mainMenu, title: "Edit")
        editMenu.addItem(NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z"))
        editMenu.addItem(NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "Z"))
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        editMenu.addItem(NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        editMenu.addItem(NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        editMenu.addItem(NSMenuItem.separator())
        let copyNoteItem = NSMenuItem(title: "Copy Note", action: #selector(AppDelegate.copyNote), keyEquivalent: "c")
        copyNoteItem.keyEquivalentModifierMask = [.command, .shift]
        copyNoteItem.target = delegate
        editMenu.addItem(copyNoteItem)
        let clearDraftItem = NSMenuItem(title: "Clear Draft…", action: #selector(AppDelegate.clearDraft), keyEquivalent: "\u{8}")
        clearDraftItem.keyEquivalentModifierMask = [.command, .shift]
        clearDraftItem.target = delegate
        editMenu.addItem(clearDraftItem)

        // Window menu
        let noteMenu = addSubmenu(to: mainMenu, title: "Note")
        let sendItem = NSMenuItem(title: "Send Note", action: #selector(AppDelegate.sendNote), keyEquivalent: "s")
        sendItem.target = delegate
        noteMenu.addItem(sendItem)

        let windowMenu = addSubmenu(to: mainMenu, title: "Window")
        windowMenu.addItem(NSMenuItem(title: "Minimize", action: #selector(NSWindow.miniaturize(_:)), keyEquivalent: "m"))
        windowMenu.addItem(NSMenuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        windowMenu.addItem(NSMenuItem.separator())
        let openWindowItem = NSMenuItem(title: "Open \(AppConstants.appName) Window", action: #selector(AppDelegate.openJotDownWindow), keyEquivalent: "")
        openWindowItem.target = delegate
        openWindowItem.setShortcut(for: .toggleJotDownWindow)
        windowMenu.addItem(openWindowItem)
        windowMenu.addItem(NSMenuItem.separator())
        let pinItem = NSMenuItem(title: "Pin/Unpin JotDown Window to Top", action: #selector(AppDelegate.togglePinToTop), keyEquivalent: "p")
        pinItem.target = delegate
        windowMenu.addItem(pinItem)

        // Help menu. macOS adds the field which searches all menus
        let helpMenu = addSubmenu(to: mainMenu, title: "Help")
        func addHelpItem(_ title: String, _ action: Selector) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = delegate
            helpMenu.addItem(item)
        }
        addHelpItem(AccessibilityText.EditorMenu.welcomeGuide, #selector(AppDelegate.openWelcomeWindow))
        helpMenu.addItem(NSMenuItem.separator())
        addHelpItem("\(AppConstants.appName) Website", #selector(AppDelegate.openWebsite))
        addHelpItem("Privacy Policy", #selector(AppDelegate.openPrivacyPolicy))
        helpMenu.addItem(NSMenuItem.separator())
        addHelpItem("Report an Issue…", #selector(AppDelegate.reportIssue))
        NSApp.helpMenu = helpMenu

        // Tell NSApp to manage this as the window menu (enables automatic window list)
        NSApp.windowsMenu = windowMenu
        NSApp.mainMenu = mainMenu
    }

    private static func addSubmenu(to menu: NSMenu, title: String) -> NSMenu {
        let item = NSMenuItem()
        menu.addItem(item)
        let submenu = NSMenu(title: title)
        item.submenu = submenu
        return submenu
    }
}
