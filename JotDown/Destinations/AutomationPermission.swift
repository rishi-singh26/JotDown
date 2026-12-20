//
//  AutomationPermission.swift
//  JotDown
//

import AppKit
import CoreServices

enum AutomationStatus: Equatable {
    case allowed
    case denied
    case notDetermined
    /// The app can't be asked while it isn't running, and asking must not launch it
    case targetNotRunning
}

/// Whether JotDown may control another app
protocol AutomationPermissionChecking: Sendable {
    func status(bundleID: String) async -> AutomationStatus
    /// Like `status`, but starts the app hidden if it is not running and quits it again, so there is
    /// always an answer. It never shows the macOS prompt
    func check(bundleID: String) async -> AutomationStatus
    /// Starts the app if needed and lets macOS ask the user
    func request(bundleID: String) async -> AutomationStatus
}

struct SystemAutomationPermission: AutomationPermissionChecking {
    private static let eventNotPermitted: OSStatus = -1743
    private static let wouldRequireConsent: OSStatus = -1744
    private static let processNotFound: OSStatus = -600

    static func map(_ code: OSStatus) -> AutomationStatus {
        switch code {
        case noErr: .allowed
        case eventNotPermitted: .denied
        case wouldRequireConsent: .notDetermined
        case processNotFound: .targetNotRunning
        default: .notDetermined
        }
    }

    func status(bundleID: String) async -> AutomationStatus {
        // The call can wait for the user, so it never runs on the main thread
        await Task.detached { Self.determine(bundleID: bundleID, ask: false) }.value
    }

    func check(bundleID: String) async -> AutomationStatus {
        let launched = await Self.launchInBackground(bundleID: bundleID)
        let status = await Task.detached { Self.determine(bundleID: bundleID, ask: false) }.value
        await Self.quitIfStillHidden(launched)
        return status
    }

    func request(bundleID: String) async -> AutomationStatus {
        let launched = await Self.launchInBackground(bundleID: bundleID)
        let status = await Task.detached { Self.determine(bundleID: bundleID, ask: true) }.value
        await Self.quitIfStillHidden(launched)
        return status
    }

    private static func determine(bundleID: String, ask: Bool) -> AutomationStatus {
        let target = NSAppleEventDescriptor(bundleIdentifier: bundleID)
        guard let descriptor = target.aeDesc else { return .notDetermined }
        return map(AEDeterminePermissionToAutomateTarget(descriptor, typeWildCard, typeWildCard, ask))
    }

    /// Starts the app without showing it. Returns it only when this call started it
    @MainActor
    private static func launchInBackground(bundleID: String) async -> NSRunningApplication? {
        guard NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty,
              let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        configuration.hides = true
        guard let app = try? await NSWorkspace.shared.openApplication(at: url, configuration: configuration) else { return nil }
        // It can only be asked once it is ready to receive Apple events
        for _ in 0..<33 where !app.isFinishedLaunching {
            try? await Task.sleep(for: .milliseconds(150))
        }
        return app
    }

    /// An app which JotDown started for the check goes away again, unless the user has brought it forward
    @MainActor
    private static func quitIfStillHidden(_ app: NSRunningApplication?) {
        guard let app, !app.isTerminated, app.isHidden else { return }
        app.terminate()
    }
}
