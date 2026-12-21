//
//  WelcomeView.swift
//  JotDown
//

import SwiftUI
import KeyboardShortcuts

/// The first thing a new user sees
struct WelcomeView: View {
    let getStarted: () -> Void

    @Environment(\.openURL) private var openURL
    @StateObject private var launchAtLogin = LaunchAtLoginManager()
    @StateObject private var access: AutomationAccess

    init(
        settings: AppleNotesSettings,
        permission: any AutomationPermissionChecking = SystemAutomationPermission(),
        getStarted: @escaping () -> Void
    ) {
        self.getStarted = getStarted
        _access = StateObject(wrappedValue: AutomationAccess(checker: permission, settings: settings))
    }

    var body: some View {
        VStack(spacing: 0) {
            Image("AppIconImage")
                .resizable()
                .frame(width: 76, height: 76)
                .accessibilityHidden(true)
                .padding(.top, 30)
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
                    detail: "Popup \(hotkeyText(.toggleMenuBarPopup)), window \(hotkeyText(.toggleJotDownWindow)). You can change these in Settings.",
                    spokenDetail: "Popup \(spokenHotkey(.toggleMenuBarPopup)), window \(spokenHotkey(.toggleJotDownWindow)). You can change these in Settings."
                ) {
                    KeyCaps(shortcut: KeyboardShortcuts.getShortcut(for: .toggleMenuBarPopup))
                }
                permissionRow(
                    target: .notes, icon: "lock.fill", tint: Color(hex: 0xFF9500),
                    title: "Save with AppleScript",
                    detail: "Lets \(AppConstants.appName) add notes to Apple Notes, in a folder named \(AppConstants.appName)."
                )
                permissionRow(
                    target: .shortcutsEvents, icon: "bolt.fill", tint: Color(hex: 0x5B7CFA),
                    title: "Send with a Shortcut",
                    detail: "Optional. Lets \(AppConstants.appName) run the shortcut, which saves without opening Notes."
                )
                row(
                    icon: "plus.app.fill", tint: Color(hex: 0x34C759),
                    title: "Add the shortcut",
                    detail: "Adds “\(AppleNotesDestination.shortcutName)”. Verify it afterwards in Settings.",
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
                GetStartedButton(action: getStarted)
            }
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 22)
        .frame(width: 520, height: 624)
        .task { await access.refresh() }
        // The user may have allowed an app in System Settings and come back
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await access.refresh() }
        }
    }

    private func spokenHotkey(_ name: KeyboardShortcuts.Name) -> String {
        AccessibilityText.spoken(shortcut: KeyboardShortcuts.getShortcut(for: name))
    }

    private func hotkeyText(_ name: KeyboardShortcuts.Name) -> String {
        KeyboardShortcuts.getShortcut(for: name)?.description ?? "(none)"
    }

    /// Either permission can be given, or both; neither is needed to get started
    private func permissionRow(target: AutomationTarget, icon: String, tint: Color, title: String, detail: String) -> some View {
        let status = access.status(of: target)
        return row(icon: icon, tint: tint, title: title, detail: status == .allowed ? "Allowed. \(detail)" : "macOS asks once. \(detail)") {
            if status == .allowed {
                StatusBadge(title: "Allowed", tone: .good)
            } else if status == .denied {
                Button("Privacy Settings…") {
                    if let url = AppleNotesDestination.automationSettingsURL { openURL(url) }
                }
                .buttonStyle(PillButtonStyle())
            } else {
                Button("Allow…") { Task { await access.request(target) } }
                    .buttonStyle(PillButtonStyle())
                    .disabled(access.requesting.contains(target))
            }
        }
    }

    private func row<Trailing: View>(
        icon: String, tint: Color, title: String, detail: String, spokenDetail: String? = nil, showsDivider: Bool = true,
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
                        .accessibilityLabel(spokenDetail ?? detail)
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

/// The yellow button which ends the welcome
struct GetStartedButton: View {
    let action: () -> Void

    static let height: CGFloat = 34

    var body: some View {
        Button(action: action) {
            Text("Get Started")
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(Theme.onYellow)
                .padding(.horizontal, 6)
                .frame(maxHeight: .infinity)
        }
        .tint(Theme.yellow)
        .buttonBorderShape(.capsule)
        .prominentGlassButtonStyle()
        .frame(height: Self.height)
        .keyboardShortcut(.defaultAction)
    }
}
