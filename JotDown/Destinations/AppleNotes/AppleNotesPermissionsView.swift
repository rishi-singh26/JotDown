//
//  AppleNotesPermissionsView.swift
//  JotDown
//

import SwiftUI

/// What JotDown may do in Notes and Shortcuts, and where to allow it
struct AppleNotesPermissionsView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.settingsFocus) private var focus
    @StateObject private var access: AutomationAccess

    init(
        destination: AppleNotesDestination,
        checker: any AutomationPermissionChecking = SystemAutomationPermission(),
        shortcuts: any ShortcutLooking = SystemShortcutLookup()
    ) {
        _access = StateObject(wrappedValue: AutomationAccess(checker: checker, shortcuts: shortcuts, settings: destination.settings))
    }

    var body: some View {
        SettingsGroup(title: "Apple Notes") {
            permissionRow(
                target: .notes, title: "Control Apple Notes",
                detail: "Needed to save with AppleScript.", showsDivider: true
            )
            permissionRow(
                target: .shortcutsEvents, title: "Control Shortcuts",
                detail: "Needed to send with the shortcut, and to verify it.", showsDivider: true
            )
            checkRow
        }
        .task { await access.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await access.refresh() }
        }
    }

    // MARK: - Pieces
    /// Looks both permissions up and whether the shortcut is still there
    private var checkRow: some View {
        SettingsRow(title: "Check permissions", detail: checkDetail, showsDivider: false) {
            HStack(spacing: 8) {
                if access.isChecking { ProgressView().controlSize(.small) }
                Button("Check") { Task { await access.check() } }
                    .buttonStyle(PillButtonStyle())
                    .disabled(access.isChecking || access.isRequesting)
            }
        }
    }

    private var checkDetail: String {
        switch access.shortcutFound {
        case true?: "Looks up both permissions and the shortcut. The shortcut was found."
        case false?: "Looks up both permissions and the shortcut. The shortcut was not found, so it is no longer verified and notes are sent with AppleScript."
        case nil: "Starts Notes and Shortcuts for a moment to ask them, without showing any prompt."
        }
    }

    private func permissionRow(target: AutomationTarget, title: String, detail: String, showsDivider: Bool) -> some View {
        let status = access.status(of: target)
        let opensSettings = status == .allowed || status == .denied
        let highlighted = SettingsNavigator.isHighlighted(focus: focus, row: target.rawValue, isResolved: status == .allowed)
        return SettingsRow(title: title, detail: detail, showsDivider: showsDivider) {
            HStack(spacing: 10) {
                PermissionBadge(status: status)
                Button(opensSettings ? "Privacy Settings…" : "Allow…") {
                    if opensSettings {
                        if let url = AppleNotesDestination.automationSettingsURL { openURL(url) }
                    } else {
                        Task { await access.request(target) }
                    }
                }
                .buttonStyle(PillButtonStyle())
                .disabled(access.requesting.contains(target) || access.isChecking)
            }
        }
        .needsAttention(highlighted, label: title)
    }
}

/// How far a permission has got, as a badge
struct PermissionBadge: View {
    let status: AutomationStatus

    var body: some View {
        switch status {
        case .allowed: StatusBadge(title: "Allowed", tone: .good)
        case .denied: StatusBadge(title: "Not allowed", tone: .warning)
        case .notDetermined: StatusBadge(title: "Not asked", tone: .neutral)
        case .targetNotRunning: StatusBadge(title: "Not checked", tone: .neutral)
        }
    }
}
