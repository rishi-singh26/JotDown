//
//  WelcomeView.swift
//  JotDown
//

import SwiftUI
import KeyboardShortcuts

/// The first thing a new user sees
struct WelcomeView: View {
    let permission: any AutomationPermissionChecking
    let getStarted: () -> Void

    @Environment(\.openURL) private var openURL
    @StateObject private var launchAtLogin = LaunchAtLoginManager()
    @State private var notesStatus: AutomationStatus = .notDetermined
    @State private var isRequesting = false

    init(permission: any AutomationPermissionChecking = SystemAutomationPermission(), getStarted: @escaping () -> Void) {
        self.permission = permission
        self.getStarted = getStarted
    }

    var body: some View {
        VStack(spacing: 0) {
            AppTile(size: 68)
                .padding(.top, 34)
            Text("Welcome to \(AppConstants.appName)")
                .font(.system(size: 24, weight: .bold))
                .padding(.top, 16)
                .accessibilityAddTraits(.isHeader)
            Text("Catch a thought from the menu bar.\nIt goes straight into Apple Notes.")
                .font(.system(size: 13.5))
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .padding(.top, 6)

            VStack(spacing: 0) {
                row(
                    icon: "keyboard", tint: Color(hex: 0x8E5CF5),
                    title: "Open it from anywhere",
                    detail: "Popup \(hotkeyText(.toggleMenuBarPopup)), window \(hotkeyText(.toggleJotDownWindow)). You can change these in Settings."
                ) {
                    KeyCaps(shortcut: KeyboardShortcuts.getShortcut(for: .toggleMenuBarPopup))
                }
                row(
                    icon: "lock.fill", tint: Color(hex: 0xFF9500),
                    title: "Let \(AppConstants.appName) save to Notes",
                    detail: notesStatus == .allowed ? "Allowed. Notes go into a folder named \(AppConstants.appName)." : "macOS asks once. Notes go into a folder named \(AppConstants.appName)."
                ) {
                    if notesStatus == .allowed {
                        StatusBadge(title: "Allowed", tone: .good)
                    } else {
                        Button("Allow…") { Task { await allow() } }
                            .buttonStyle(PillButtonStyle())
                            .disabled(isRequesting)
                    }
                }
                row(
                    icon: "bolt.fill", tint: Color(hex: 0x5B7CFA),
                    title: "Send without opening Notes",
                    detail: "Optional. Adds the “\(AppleNotesDestination.shortcutName)” shortcut.",
                    showsDivider: false
                ) {
                    Button("Add Shortcut") {
                        if let url = URL(string: AppleNotesDestination.shortcutURL) { openURL(url) }
                    }
                    .buttonStyle(PillButtonStyle())
                }
            }
            .background(Theme.groupFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.top, 22)

            Spacer(minLength: 16)

            HStack {
                Toggle("Open at login", isOn: Binding(
                    get: { launchAtLogin.isEnabled || launchAtLogin.requiresApproval },
                    set: { launchAtLogin.setEnabled($0) }
                ))
                .toggleStyle(.checkbox)
                Spacer()
                Button(action: getStarted) {
                    Text("Get Started")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(Theme.onYellow)
                        .padding(.horizontal, 16)
                        .frame(height: 34)
                        .background(Theme.yellow, in: Capsule())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 22)
        .frame(width: 520, height: 548)
        .task { notesStatus = await permission.status(bundleID: AppleNotesDestination.notesBundleID) }
    }

    private func hotkeyText(_ name: KeyboardShortcuts.Name) -> String {
        KeyboardShortcuts.getShortcut(for: name)?.description ?? "(none)"
    }

    private func allow() async {
        isRequesting = true
        notesStatus = await permission.request(bundleID: AppleNotesDestination.notesBundleID)
        isRequesting = false
    }

    private func row<Trailing: View>(
        icon: String, tint: Color, title: String, detail: String, showsDivider: Bool = true,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                AppTile(systemImage: icon, fill: AnyShapeStyle(tint), foreground: .white)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 13, weight: .semibold))
                    Text(detail)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                trailing()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            if showsDivider {
                Rectangle().fill(Theme.separator).frame(height: 1)
            }
        }
    }
}
