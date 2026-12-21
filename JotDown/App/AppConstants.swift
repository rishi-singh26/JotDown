//
//  AppConstants.swift
//  JotDown
//
//  Created by Rishi Singh on 23/06/25.
//

import Foundation

class AppConstants {
    static let width = 600
    static let height = 450
    static let minWidth = 400
    static let minHeight = 300
    static let appName = "JotDown"

    enum Keys {
        static let quickPadDraft = "QuickPadDraft"
        static let monospaced = "monospaced"
        static let fontSize = "fontSize"
        static let windowTranslucent = "windowTranslucent"
        static let popupTranslucent = "popupTranslucent"
        static let showsDestinationInPopup = "showsDestinationInPopup"
        static let showsDestinationInWindow = "showsDestinationInWindow"
        static let popupWidth = "popupWidth"
        static let popupHeight = "popupHeight"
        static let shortcutVerified = "shortcutVerified"
        static let useShortcutToSave = "useShortcutToSave"
        static let notesPermission = "notesPermission"
        static let shortcutsPermission = "shortcutsPermission"
        static let defaultDestination = "defaultDestination"
        static let onboardingCompleted = "hasCompletedOnboarding"
        static let onboardingStarted = "hasStartedOnboarding"
    }
}
