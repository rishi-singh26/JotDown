//
//  SettingsNavigator.swift
//  JotDown
//

import SwiftUI

/// Which page the settings window shows, and which row on it needs the user's attention.
/// The editor sets it before the window opens, so the window can be opened where the problem is
@MainActor
final class SettingsNavigator: ObservableObject {
    /// Moving to another page drops the mark, which belonged to the page the user was sent to
    @Published var pane: SettingsPane? = .general {
        didSet { if pane != oldValue { focus = nil } }
    }
    /// Names a row, such as an `AutomationTarget`; the page marks it while it is not resolved
    @Published private(set) var focus: String?

    func show(_ pane: SettingsPane, focus: String? = nil) {
        self.pane = pane
        self.focus = focus
    }

    /// Whether a row is the one the user was sent to and is still unresolved, so the mark goes
    /// away by itself once the problem is fixed
    nonisolated static func isHighlighted(focus: String?, row: String, isResolved: Bool) -> Bool {
        focus == row && !isResolved
    }

    /// The next time the window opens it starts on the first page
    func reset() {
        pane = .general
        focus = nil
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
    func needsAttention(_ isOn: Bool) -> some View {
        background {
            if isOn {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Theme.statusOrange.opacity(0.12))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.statusOrange.opacity(0.6), lineWidth: 1))
                    .padding(.horizontal, 6)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityHint(isOn ? "Needs your attention" : "")
    }
}
