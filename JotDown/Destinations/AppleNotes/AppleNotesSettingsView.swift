//
//  AppleNotesSettingsView.swift
//  JotDown
//

import SwiftUI

/// How notes reach Apple Notes, and what JotDown may do there
struct AppleNotesSettingsView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.settingsFocus) private var focus
    @ObservedObject private var settings: AppleNotesSettings
    @StateObject private var verifier: ShortcutVerifier
    @StateObject private var access: AutomationAccess

    init(
        destination: AppleNotesDestination,
        checker: any AutomationPermissionChecking = SystemAutomationPermission(),
        shortcuts: any ShortcutLooking = SystemShortcutLookup()
    ) {
        settings = destination.settings
        _access = StateObject(wrappedValue: AutomationAccess(checker: checker, shortcuts: shortcuts, settings: destination.settings))
        _verifier = StateObject(wrappedValue: ShortcutVerifier(destination: destination))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            SettingsGroup(title: "How notes are sent") {
                // The same order as the destination menu in the editor
                let methods = AppleNotesMethod.allCases
                ForEach(Array(methods.enumerated()), id: \.element) { index, method in
                    methodRow(method)
                    if index < methods.count - 1 {
                        Rectangle().fill(Theme.separator).frame(height: 1).padding(.horizontal, 14)
                    }
                }
            }

            SettingsGroup(title: "Permissions") {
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

            Label("Monospaced text isn’t kept when sending with the Shortcut.", systemImage: "info.circle")
                .font(.system(size: 11.5))
                .foregroundStyle(Theme.secondaryText)
                .padding(.leading, 14)
        }
        .task { await access.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await access.refresh() }
        }
        .alert("Could not verify shortcut!", isPresented: $verifier.showError) {
            Button("Ok", role: .cancel) { }
        } message: {
            Text("Please check that the shortcut name has not been changed.")
        }
    }

    // MARK: - Pieces
    @ViewBuilder
    private func methodRow(_ method: AppleNotesMethod) -> some View {
        switch method {
        case .appleScript:
            radioRow(
                title: AppleNotesMethod.appleScript.title,
                detail: "Uses AppleScript. Notes may open briefly in the background.",
                isSelected: settings.method == .appleScript,
                isEnabled: true,
                needsAttention: false,
                select: { settings.method = .appleScript }
            ) { EmptyView() } actions: { EmptyView() }
        case .shortcut:
            radioRow(
                title: AppleNotesMethod.shortcut.title,
                detail: "Saves quietly in the background. Keep the shortcut named “\(AppleNotesDestination.shortcutName)”; you can change what it does. If it fails, \(AppConstants.appName) saves directly and tells you.",
                isSelected: settings.method == .shortcut,
                isEnabled: settings.isShortcutVerified,
                needsAttention: SettingsNavigator.isHighlighted(
                    focus: focus, row: AppleNotesDestination.shortcutFocus, isResolved: settings.isShortcutVerified
                ),
                select: { settings.method = .shortcut }
            ) {
                StatusBadge(title: settings.isShortcutVerified ? "Verified" : "Not verified", tone: settings.isShortcutVerified ? .good : .neutral)
            } actions: {
                shortcutActions
            }
        }
    }

    @ViewBuilder
    private var shortcutActions: some View {
        HStack(spacing: 8) {
            if settings.isShortcutVerified {
                Button("Open in Shortcuts") {
                    let name = AppleNotesDestination.shortcutName.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
                    if let url = URL(string: "shortcuts://open-shortcut?name=\(name)") { openURL(url) }
                }
            } else {
                Button("Add Shortcut") {
                    if let url = URL(string: AppleNotesDestination.shortcutURL) { openURL(url) }
                }
            }
            Button(settings.isShortcutVerified ? "Verify Again" : "Verify") {
                Task { await verifier.verify() }
            }
            .disabled(verifier.isVerifying)
            if verifier.isVerifying { ProgressView().controlSize(.small) }
        }
        .buttonStyle(PillButtonStyle())
        .padding(.top, 10)
    }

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
        .needsAttention(highlighted)
    }

    private func radioRow<Badge: View, Actions: View>(
        title: String,
        detail: String,
        isSelected: Bool,
        isEnabled: Bool,
        needsAttention: Bool,
        select: @escaping () -> Void,
        @ViewBuilder badge: () -> Badge,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Button(action: select) {
                ZStack {
                    Circle().strokeBorder(Color.primary.opacity(0.3), lineWidth: isSelected ? 0 : 1.5)
                    if isSelected {
                        Circle().fill(Theme.yellow)
                        Circle().fill(Theme.onYellow).frame(width: 6, height: 6)
                    }
                }
                .frame(width: 16, height: 16)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(!isEnabled)
            .opacity(isEnabled ? 1 : 0.4)
            .padding(.top, 1)
            .accessibilityLabel(title)
            .accessibilityAddTraits(isSelected ? .isSelected : [])

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(title).font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    badge()
                }
                Text(detail)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                actions()
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .needsAttention(needsAttention)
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

extension AppleNotesDestination: ConfigurableDestination {
    var settingsView: AnyView {
        AnyView(AppleNotesSettingsView(destination: self))
    }
}
