//
//  AppController.swift
//  JotDown
//
//  Created by Rishi Singh on 21/06/25.
//

import Foundation
import Combine
import SwiftUI

@MainActor
final class AppController: ObservableObject {
    static let shared = AppController(defaults: AppEnvironment.defaults) // Singleton instance

    // MARK: - Note text
    @AppStorage var noteText: String

    // MARK: - Settings properties
    @AppStorage var monospaced: Bool
    @AppStorage var fontSize: Double
    @AppStorage var isWindowTranslucent: Bool
    @AppStorage var isPopupTranslucent: Bool

    // MARK: - Shortcut setup properties
    @AppStorage var isShortcutVerified: Bool {
        didSet {
            if isShortcutVerified == false {
                useShortcutToSave = false
            }
        }
    }

    @AppStorage var useShortcutToSave: Bool

    init(defaults: UserDefaults) {
        _noteText = AppStorage(wrappedValue: "", AppConstants.Keys.quickPadDraft, store: defaults)
        _monospaced = AppStorage(wrappedValue: false, AppConstants.Keys.monospaced, store: defaults)
        _fontSize = AppStorage(wrappedValue: 15.0, AppConstants.Keys.fontSize, store: defaults)
        _isWindowTranslucent = AppStorage(wrappedValue: false, AppConstants.Keys.windowTranslucent, store: defaults)
        _isPopupTranslucent = AppStorage(wrappedValue: false, AppConstants.Keys.popupTranslucent, store: defaults)
        _isShortcutVerified = AppStorage(wrappedValue: false, AppConstants.Keys.shortcutVerified, store: defaults)
        _useShortcutToSave = AppStorage(wrappedValue: false, AppConstants.Keys.useShortcutToSave, store: defaults)
    }
}
