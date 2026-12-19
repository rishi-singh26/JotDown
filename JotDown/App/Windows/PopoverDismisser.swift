//
//  PopoverDismisser.swift
//  JotDown
//

import AppKit

/// Closes a transient popover when the user moves on to another app.
/// A transient popover stops doing that by itself once a menu was opened from it
@MainActor
final class PopoverDismisser {
    private let close: @MainActor () -> Void
    private let center: NotificationCenter
    private let workspaceCenter: NotificationCenter
    private let ownProcessID: pid_t

    private var clickMonitor: Any?
    private var resignObserver: NSObjectProtocol?
    private var activationObserver: NSObjectProtocol?

    /// The notification centers can be replaced to observe the reactions without touching the system
    init(
        center: NotificationCenter = .default,
        workspaceCenter: NotificationCenter = NSWorkspace.shared.notificationCenter,
        ownProcessID: pid_t = ProcessInfo.processInfo.processIdentifier,
        close: @escaping @MainActor () -> Void
    ) {
        self.center = center
        self.workspaceCenter = workspaceCenter
        self.ownProcessID = ownProcessID
        self.close = close
    }

    var isActive: Bool { resignObserver != nil }

    /// Safe to call again: the previous observers are replaced
    func start() {
        stop()
        // Clicks in other apps; clicks in JotDown's own windows never reach a global monitor
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
            Task { @MainActor in self?.close() }
        }
        resignObserver = center.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.close() }
        }
        activationObserver = workspaceCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            // Becoming active again, for example when Settings opens, is not leaving
            guard let self, app?.processIdentifier != self.ownProcessID else { return }
            Task { @MainActor in self.close() }
        }
    }

    func stop() {
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        if let resignObserver { center.removeObserver(resignObserver) }
        if let activationObserver { workspaceCenter.removeObserver(activationObserver) }
        clickMonitor = nil
        resignObserver = nil
        activationObserver = nil
    }

    deinit {
        // Observers and monitors would otherwise outlive the dismisser
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        if let resignObserver { center.removeObserver(resignObserver) }
        if let activationObserver { workspaceCenter.removeObserver(activationObserver) }
    }
}
