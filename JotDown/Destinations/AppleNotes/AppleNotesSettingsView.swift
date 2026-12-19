//
//  AppleNotesSettingsView.swift
//  JotDown
//

import SwiftUI

/// How notes reach Apple Notes, and what JotDown may do there
struct AppleNotesSettingsView: View {
    @Environment(\.openURL) private var openURL
    @ObservedObject private var settings: AppleNotesSettings
    @StateObject private var verifier: ShortcutVerifier
    @State private var permission: AutomationStatus = .targetNotRunning
    @State private var isRequesting = false

    private let checker: any AutomationPermissionChecking

    init(destination: AppleNotesDestination, checker: any AutomationPermissionChecking = SystemAutomationPermission()) {
        settings = destination.settings
        self.checker = checker
        _verifier = StateObject(wrappedValue: ShortcutVerifier(destination: destination))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            SettingsGroup(title: "How notes are sent") {
                radioRow(
                    title: "Shortcut",
                    detail: "Saves quietly in the background. Keep the shortcut named “\(AppleNotesDestination.shortcutName)”; you can change what it does. If it fails, \(AppConstants.appName) saves directly and tells you.",
                    isSelected: settings.useShortcutToSave,
                    isEnabled: settings.isShortcutVerified,
                    select: { settings.useShortcutToSave = true }
                ) {
                    StatusBadge(title: settings.isShortcutVerified ? "Verified" : "Not verified", tone: settings.isShortcutVerified ? .good : .neutral)
                } actions: {
                    shortcutActions
                }
                Rectangle().fill(Theme.separator).frame(height: 1).padding(.horizontal, 14)
                radioRow(
                    title: "Directly",
                    detail: "Uses AppleScript. Notes may open briefly in the background.",
                    isSelected: !settings.useShortcutToSave,
                    isEnabled: true,
                    select: { settings.useShortcutToSave = false }
                ) { EmptyView() } actions: { EmptyView() }
            }

            SettingsGroup(title: "Permissions") {
                SettingsRow(title: "Control Apple Notes", detail: "Needed for direct saving and verification.", showsDivider: false) {
                    HStack(spacing: 10) {
                        permissionBadge
                        Button(permission == .allowed || permission == .denied ? "Privacy Settings…" : "Allow…") {
                            if permission == .allowed || permission == .denied {
                                if let url = AppleNotesDestination.permissionRecovery.actionURL { openURL(url) }
                            } else {
                                Task { await requestPermission() }
                            }
                        }
                        .buttonStyle(PillButtonStyle())
                        .disabled(isRequesting)
                    }
                }
            }

            Label("Monospaced text isn’t kept when sending with the Shortcut.", systemImage: "info.circle")
                .font(.system(size: 11.5))
                .foregroundStyle(Theme.secondaryText)
                .padding(.leading, 14)
        }
        .task { await refreshPermission() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await refreshPermission() }
        }
        .alert("Could not verify shortcut!", isPresented: $verifier.showError) {
            Button("Ok", role: .cancel) { }
        } message: {
            Text("Please check that the shortcut name has not been changed.")
        }
    }

    // MARK: - Pieces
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

    @ViewBuilder
    private var permissionBadge: some View {
        switch permission {
        case .allowed: StatusBadge(title: "Allowed", tone: .good)
        case .denied: StatusBadge(title: "Not allowed", tone: .warning)
        case .notDetermined: StatusBadge(title: "Not asked", tone: .neutral)
        case .targetNotRunning: StatusBadge(title: "Not checked", tone: .neutral)
        }
    }

    private func radioRow<Badge: View, Actions: View>(
        title: String,
        detail: String,
        isSelected: Bool,
        isEnabled: Bool,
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
    }

    // MARK: - Permission
    private func refreshPermission() async {
        permission = await checker.status(bundleID: AppleNotesDestination.notesBundleID)
    }

    private func requestPermission() async {
        isRequesting = true
        permission = await checker.request(bundleID: AppleNotesDestination.notesBundleID)
        isRequesting = false
    }
}

extension AppleNotesDestination: ConfigurableDestination {
    var settingsView: AnyView {
        AnyView(AppleNotesSettingsView(destination: self))
    }
}
