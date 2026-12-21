//
//  WelcomePages.swift
//  JotDown
//

import SwiftUI
import KeyboardShortcuts
import ServiceManagement

/// The content of the page the welcome is on
struct WelcomePage: View {
    @ObservedObject var model: WelcomeModel
    let focus: AccessibilityFocusState<WelcomeFocus?>.Binding

    var body: some View {
        VStack(spacing: 14) {
            switch model.step {
            case .welcome: welcome
            case .notes: notes
            case .shortcut: shortcut
            case .finish: finish
            }
        }
    }

    // MARK: - Welcome
    @ViewBuilder
    private var welcome: some View {
        Image("AppIconImage")
            .resizable()
            .frame(width: 76, height: 76)
            .accessibilityHidden(true)
        title
        secondary("Catch a thought from the menu bar. It goes straight into Apple Notes.")

        card {
            fact(
                icon: "menubar.rectangle", tint: Color(hex: 0x8E5CF5),
                title: "Lives in your menu bar",
                detail: "\(AppConstants.appName) has no Dock icon unless one of its windows is open."
            )
            divider
            fact(
                icon: "note.text", tint: Color(hex: 0xFF9500),
                title: "Type, then send",
                detail: "⌘S sends your note to the \(AppConstants.appName) folder in Apple Notes.",
                spoken: "Command S sends your note to the \(AppConstants.appName) folder in Apple Notes."
            )
            divider
            fact(
                icon: "keyboard", tint: Color(hex: 0x5B7CFA),
                title: "Open it from anywhere",
                detail: popupText(KeyboardShortcuts.getShortcut(for: .toggleMenuBarPopup)?.description),
                spoken: popupText(KeyboardShortcuts.getShortcut(for: .toggleMenuBarPopup).map { AccessibilityText.spoken(shortcut: $0) })
            )
        }
        secondary("Three short steps set it up.")
    }

    private func popupText(_ keys: String?) -> String {
        guard let keys else { return "Click its icon in the menu bar." }
        return "Press \(keys) in any app, or click its icon in the menu bar."
    }

    // MARK: - Apple Notes
    @ViewBuilder
    private var notes: some View {
        title
        secondary("\(AppConstants.appName) needs your permission to add notes to Apple Notes. Press Allow, then choose Allow when macOS asks.")
        card {
            permission(.notes, title: "Control Apple Notes", detail: "Notes are added to a folder named \(AppConstants.appName).")
        }
        secondary("You can continue without it, and allow it later.")
    }

    // MARK: - Shortcut
    @ViewBuilder
    private var shortcut: some View {
        title
        secondary("A shortcut saves quietly, without opening Notes. Skip this step to keep saving with AppleScript.")
        card {
            permission(.shortcutsEvents, title: "1. Allow Shortcuts Events", detail: "Lets \(AppConstants.appName) run the shortcut.")
            divider
            addShortcutRow
            divider
            verifyRow
            if model.settings.isShortcutVerified {
                divider
                methodRow
            }
        }
        savingNotice
    }

    private var addShortcutRow: some View {
        HStack(spacing: 12) {
            rowText(
                title: "2. Add the shortcut",
                detail: "Adds “\(AppleNotesDestination.shortcutName)” to Shortcuts. Keep that name."
            )
            if model.isShortcutAdded || model.settings.isShortcutVerified { StatusBadge(title: "Added") }
            Button("Add Shortcut", action: model.addShortcut)
                .buttonStyle(PillButtonStyle())
                .accessibilityLabel(AccessibilityText.Welcome.addShortcut)
                .accessibilityHint(AccessibilityText.opensInBrowser)
        }
        .padding(14)
    }

    private var verifyRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            rowText(title: "3. Verify it", detail: "Runs the shortcut once, which creates a test note in Apple Notes.")
            HStack(spacing: 8) {
                badge(model.verificationTitle, tone: model.settings.isShortcutVerified ? .good : .neutral)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(model.verificationLabel)
                    .accessibilityFocused(focus, equals: .verification)
                Spacer()
                if model.verifier.isVerifying { ProgressView().controlSize(.small) }
                Button(model.settings.isShortcutVerified ? "Verify Again" : "Verify") {
                    Task { await model.verify() }
                }
                .buttonStyle(PillButtonStyle())
                .disabled(model.isBusy)
                .accessibilityLabel(model.settings.isShortcutVerified
                    ? AccessibilityText.Welcome.verifyShortcutAgain
                    : AccessibilityText.Welcome.verifyShortcut)
            }
            if let failure = model.verificationFailure, !model.verifier.isVerifying {
                Text(failure)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.statusOrange)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true) // the badge says it
            }
        }
        .padding(14)
    }

    private var methodRow: some View {
        HStack(spacing: 12) {
            rowText(title: "4. Send with", detail: "You can change this later in Settings.")
            SegmentedPill(
                label: "Send with",
                selection: Binding(get: { model.settings.method }, set: { model.select($0) }),
                options: AppleNotesMethod.allCases.map { ($0.title, $0) }
            )
        }
        .padding(14)
    }

    // MARK: - Shortcuts and finish
    @ViewBuilder
    private var finish: some View {
        title
        HotkeysPane()
        SettingsGroup(title: "While \(AppConstants.appName) is in front") {
            keys("Send note", SendButton.shortcutSymbols)
            keys("Copy note", AccessibilityText.EditorMenu.copyNoteKeys)
            keys("Clear draft", AccessibilityText.EditorMenu.clearDraftKeys)
            keys("Keep window on top", AccessibilityText.EditorMenu.keepOnTopKeys)
            keys("Settings", AccessibilityText.EditorMenu.settingsKeys)
        }
        card { loginRow }
        savingNotice
        secondary("Open this guide again from the Help menu, or from More actions in the popup.")
    }

    private func keys(_ action: String, _ symbols: String) -> some View {
        HStack {
            Text(action).font(.system(size: 12.5))
            Spacer()
            Text(symbols).font(.system(size: 12.5, weight: .semibold))
        }
        .padding(.horizontal, 14)
        .frame(height: 24)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(AccessibilityText.Welcome.shortcut(action, keys: symbols))
    }

    private var loginRow: some View {
        let manager = model.launchAtLogin
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Toggle("Open at login", isOn: Binding(
                    get: { manager.isEnabled || manager.requiresApproval },
                    set: { manager.setEnabled($0) }
                ))
                .toggleStyle(.checkbox)
                if manager.requiresApproval {
                    Text("Allow \(AppConstants.appName) in Login Items to finish turning this on.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.statusOrange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if manager.requiresApproval {
                Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
                    .buttonStyle(PillButtonStyle())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    // MARK: - Pieces
    private var title: some View {
        Text(model.step.title)
            .font(.system(size: 22, weight: .bold))
            .multilineTextAlignment(.center)
            .accessibilityAddTraits(.isHeader)
            .accessibilityLabel(model.titleLabel)
            .accessibilityFocused(focus, equals: .title)
    }

    private func secondary(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(Theme.secondaryText)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .background(Theme.groupFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var divider: some View {
        Rectangle().fill(Theme.separator).frame(height: 1).padding(.horizontal, 14)
    }

    private func rowText(title: String, detail: String, spoken: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 13, weight: .semibold))
            Text(detail)
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(spoken ?? detail)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func fact(icon: String, tint: Color, title: String, detail: String, spoken: String? = nil) -> some View {
        HStack(spacing: 12) {
            AppTile(systemImage: icon, fill: AnyShapeStyle(tint), foreground: .white)
            rowText(title: title, detail: detail, spoken: spoken)
        }
        .padding(14)
    }

    private func badge(_ title: String, tone: StatusBadge.Tone) -> some View {
        StatusBadge(title: title, tone: tone)
    }

    /// The same rows for both permissions. The badge stays whatever happens, so the focus has a place
    private func permission(_ target: AutomationTarget, title: String, detail: String) -> some View {
        let status = model.access.status(of: target)
        let tone: StatusBadge.Tone = status == .allowed ? .good : status == .denied ? .warning : .neutral
        return VStack(alignment: .leading, spacing: 8) {
            rowText(title: title, detail: detail)
            HStack(spacing: 8) {
                badge(model.statusTitle(of: target), tone: tone)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(model.statusLabel(of: target))
                    .accessibilityFocused(focus, equals: .permission(target))
                Spacer()
                if model.access.requesting.contains(target) { ProgressView().controlSize(.small) }
                permissionButtons(target, status: status)
                    .buttonStyle(PillButtonStyle())
                    .disabled(model.isBusy)
            }
            if status == .denied {
                Text("Turn on \(target.appName) under Privacy & Security › Automation › \(AppConstants.appName).")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.statusOrange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
    }

    @ViewBuilder
    private func permissionButtons(_ target: AutomationTarget, status: AutomationStatus) -> some View {
        switch status {
        case .allowed:
            EmptyView()
        case .denied:
            Button("Privacy Settings…", action: model.openPrivacySettings)
                .accessibilityLabel(AccessibilityText.Welcome.openPrivacySettings(target.appName))
            Button("Check Again") { Task { await model.checkAgain(target) } }
                .accessibilityLabel(AccessibilityText.Welcome.checkAgain(target.appName))
        case .notDetermined, .targetNotRunning:
            Button("Allow…") { Task { await model.allow(target) } }
                .accessibilityLabel(AccessibilityText.Welcome.allow(target.appName))
        }
    }

    private var savingNotice: some View {
        let state = model.savingState
        let (symbol, color): (String, Color) = switch state {
        case .ready: ("checkmark.circle", Theme.statusGreen)
        case .willAsk: ("info.circle", Theme.secondaryText)
        case .blocked: ("exclamationmark.triangle", Theme.statusOrange)
        }
        return Label(state.message, systemImage: symbol)
            .font(.system(size: 12))
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}
