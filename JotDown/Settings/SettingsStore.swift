//
//  SettingsStore.swift
//  JotDown
//
//  Created by Rishi Singh on 21/06/25.
//

import SwiftUI

/// The draft note and the app wide preferences
@MainActor
final class SettingsStore: ObservableObject {
    // MARK: - Note text
    @AppStorage var noteText: String

    // MARK: - Settings properties
    @AppStorage var monospaced: Bool
    @AppStorage var fontSize: Double
    @AppStorage var isWindowTranslucent: Bool
    @AppStorage var isPopupTranslucent: Bool
    @AppStorage var defaultDestinationID: String
    /// Whether the destination picker is in the toolbar, of the menu bar popup and of the window
    @AppStorage var showsDestinationInPopup: Bool
    @AppStorage var showsDestinationInWindow: Bool
    @AppStorage var popupWidth: PopupWidth
    @AppStorage var popupHeight: PopupHeight

    init(defaults: UserDefaults) {
        _noteText = AppStorage(wrappedValue: "", AppConstants.Keys.quickPadDraft, store: defaults)
        _monospaced = AppStorage(wrappedValue: false, AppConstants.Keys.monospaced, store: defaults)
        _fontSize = AppStorage(wrappedValue: 15.0, AppConstants.Keys.fontSize, store: defaults)
        _isWindowTranslucent = AppStorage(wrappedValue: false, AppConstants.Keys.windowTranslucent, store: defaults)
        _isPopupTranslucent = AppStorage(wrappedValue: false, AppConstants.Keys.popupTranslucent, store: defaults)
        _defaultDestinationID = AppStorage(wrappedValue: "", AppConstants.Keys.defaultDestination, store: defaults)
        _showsDestinationInPopup = AppStorage(wrappedValue: true, AppConstants.Keys.showsDestinationInPopup, store: defaults)
        _showsDestinationInWindow = AppStorage(wrappedValue: true, AppConstants.Keys.showsDestinationInWindow, store: defaults)
        _popupWidth = AppStorage(wrappedValue: .regular, AppConstants.Keys.popupWidth, store: defaults)
        _popupHeight = AppStorage(wrappedValue: .regular, AppConstants.Keys.popupHeight, store: defaults)
    }

    /// The menu bar popup's size, as chosen
    var popupSize: PopupSize {
        get { PopupSize(width: popupWidth, height: popupHeight) }
        set {
            popupWidth = newValue.width
            popupHeight = newValue.height
        }
    }

    /// Whether the toolbar of the popup, or of the window, shows the destination picker
    func showsDestination(inWindow: Bool) -> Bool {
        inWindow ? showsDestinationInWindow : showsDestinationInPopup
    }

    func resetPopupSize() {
        popupSize = .standard
    }
}
