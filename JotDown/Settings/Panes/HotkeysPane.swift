//
//  HotkeysPane.swift
//  JotDown
//

import SwiftUI
import KeyboardShortcuts


/// The shortcuts which work from anywhere
struct HotkeysPane: View {
    var body: some View {
        hotkeys
    }

    private var hotkeys: some View {
        SettingsGroup(title: "Hotkeys") {
            SettingsRow(title: "Show or hide the popup") {
                KeyboardShortcuts.Recorder("", name: .toggleMenuBarPopup)
                    .accessibilityLabel(AccessibilityText.Hotkey.popup)
                    .accessibilityHint(AccessibilityText.recorderHint)
            }
            SettingsRow(title: "Open the \(AppConstants.appName) window", showsDivider: false) {
                KeyboardShortcuts.Recorder("", name: .toggleJotDownWindow)
                    .accessibilityLabel(AccessibilityText.Hotkey.window)
                    .accessibilityHint(AccessibilityText.recorderHint)
            }
        }
    }
}
