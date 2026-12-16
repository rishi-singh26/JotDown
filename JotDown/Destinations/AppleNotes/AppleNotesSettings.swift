//
//  AppleNotesSettings.swift
//  JotDown
//

import SwiftUI

/// Settings of the Apple Notes destination
@MainActor
final class AppleNotesSettings: ObservableObject {
    @AppStorage var isShortcutVerified: Bool {
        didSet {
            if isShortcutVerified == false {
                useShortcutToSave = false
            }
        }
    }

    @AppStorage var useShortcutToSave: Bool

    init(defaults: UserDefaults) {
        _isShortcutVerified = AppStorage(wrappedValue: false, AppConstants.Keys.shortcutVerified, store: defaults)
        _useShortcutToSave = AppStorage(wrappedValue: false, AppConstants.Keys.useShortcutToSave, store: defaults)
    }
}
