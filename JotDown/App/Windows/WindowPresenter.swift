//
//  WindowPresenter.swift
//  JotDown
//

import AppKit

/// Gives windows focus, and shows the app in the Dock while it has one open
@MainActor
final class WindowPresenter {
    /// Replaced by tests to observe when windows ask for focus
    var activateApp: @MainActor () -> Void = { NSApp.activate(ignoringOtherApps: true) }

    /// Puts the window above other apps and gives it keyboard focus
    func bringToFront(_ window: NSWindow?) {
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

    func showInDock() {
        NSApp.setActivationPolicy(.regular)
    }

    func hideFromDock() {
        NSApp.setActivationPolicy(.accessory)
    }
}
