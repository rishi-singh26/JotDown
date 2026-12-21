//
//  SettingsNavigator.swift
//  JotDown
//

import SwiftUI

/// Which page the settings window shows, and which row on it needs the user's attention.
/// The editor sets it before the window opens, so the window can be opened where the problem is
@MainActor
final class SettingsNavigator: ObservableObject {
    /// A row which needs attention, and the page it is on
    private struct Mark: Equatable {
        let pane: SettingsPane
        let row: String
    }

    @Published var pane: SettingsPane? = .general {
        didSet { if pane != oldValue { forgetMarkIfLeft() } }
    }
    @Published private var mark: Mark?

    /// Names a row, such as an `AutomationTarget`; the page marks it while it is not resolved.
    /// Only the page the user was sent to has one, so moving to another page drops the mark
    var focus: String? {
        guard let mark, mark.pane == pane else { return nil }
        return mark.row
    }

    func show(_ pane: SettingsPane, focus: String? = nil) {
        self.pane = pane
        mark = focus.map { Mark(pane: pane, row: $0) }
    }

    /// The pane is also changed by the sidebar while a view updates, and publishing then is not allowed.
    /// `focus` already answers nil on another page, so the mark itself is dropped right after
    private func forgetMarkIfLeft() {
        guard let mark, mark.pane != pane else { return }
        Task { @MainActor [weak self] in
            guard let self, let current = self.mark, current.pane != self.pane else { return }
            self.mark = nil
        }
    }

    /// Whether a row is the one the user was sent to and is still unresolved, so the mark goes
    /// away by itself once the problem is fixed
    nonisolated static func isHighlighted(focus: String?, row: String, isResolved: Bool) -> Bool {
        focus == row && !isResolved
    }

    /// The next time the window opens it starts on the first page
    func reset() {
        pane = .general
        mark = nil
    }
}

private struct SettingsFocusKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

extension EnvironmentValues {
    /// The row of the page which needs attention, see `SettingsNavigator.focus`
    var settingsFocus: String? {
        get { self[SettingsFocusKey.self] }
        set { self[SettingsFocusKey.self] = newValue }
    }
}

extension View {
    /// Marks a row which the user was sent to the settings to fix
    func needsAttention(_ isOn: Bool, label: String = "") -> some View {
        modifier(NeedsAttention(isOn: isOn, label: label))
    }
}

private struct NeedsAttention: ViewModifier {
    let isOn: Bool
    let label: String
    var announcer: any Announcing = SystemAnnouncer()

    func body(content: Content) -> some View {
        content.background {
            if isOn {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Theme.statusOrange.opacity(0.12))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.statusOrange.opacity(0.6), lineWidth: 1))
                    .padding(.horizontal, 6)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityHint(isOn ? AccessibilityText.needsAttention : "")
        // The user was sent here to fix this row; say so, as VoiceOver is not looking at it
        .onAppear { speak() }
        .onChange(of: isOn) { _, _ in speak() }
    }

    private func speak() {
        guard isOn else { return }
        announcer.announce(AccessibilityText.needsAttention(row: label))
    }
}
