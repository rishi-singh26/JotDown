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

    /// The windows which are open. The app has a Dock icon while there is one, and not otherwise
    private var open: Set<ObjectIdentifier> = []
    var openWindowCount: Int { open.count }

    private var closeObservers: [ObjectIdentifier: NSObjectProtocol] = [:]

    /// Shows the window of a controller in front, and the app in the Dock. When the window closes,
    /// by whatever way, it is taken off the list by itself, so no caller can forget to
    func show(_ controller: NSWindowController) {
        let id = ObjectIdentifier(controller)
        open.insert(id)
        if closeObservers[id] == nil, let window = controller.window {
            // Delivered as the window closes, not later: a window shown again at once must not be forgotten by a late call
            closeObservers[id] = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: nil) { [weak self] _ in
                MainActor.assumeIsolated { self?.forget(id) }
            }
        }
        showInDock()
        controller.showWindow(nil)
        bringToFront(controller.window)
    }

    /// Takes a window off the list, and the app out of the Dock when it was the last one
    func didClose(_ controller: NSWindowController) {
        forget(ObjectIdentifier(controller))
    }

    private func forget(_ id: ObjectIdentifier) {
        if let observer = closeObservers.removeValue(forKey: id) {
            NotificationCenter.default.removeObserver(observer)
        }
        open.remove(id)
        if open.isEmpty { hideFromDock() }
    }

    private func showInDock() {
        NSApp.setActivationPolicy(.regular)
    }

    private func hideFromDock() {
        NSApp.setActivationPolicy(.accessory)
    }
}
