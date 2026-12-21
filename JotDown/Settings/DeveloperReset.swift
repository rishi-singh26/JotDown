//
//  DeveloperReset.swift
//  JotDown
//

#if DEBUG
import Foundation

/// Puts the app's remembered state back to how a fresh install has it, for testing.
/// Only in debug builds; the keys are removed, so every value falls back to its default
struct DeveloperReset {
    /// A piece of remembered state which the developer can reset on its own
    enum Flag: CaseIterable, Identifiable {
        case welcome
        case shortcut
        case permissions
        case destination

        var id: Self { self }

        var title: String {
            switch self {
            case .welcome: "Welcome window"
            case .shortcut: "Shortcut"
            case .permissions: "Remembered permissions"
            case .destination: "Destination"
            }
        }

        /// What the user defaults hold for it
        var keys: [String] {
            switch self {
            case .welcome: [AppConstants.Keys.onboardingCompleted, AppConstants.Keys.onboardingStarted]
            case .shortcut: [AppConstants.Keys.shortcutVerified, AppConstants.Keys.useShortcutToSave]
            case .permissions: [AppConstants.Keys.notesPermission, AppConstants.Keys.shortcutsPermission]
            case .destination: [AppConstants.Keys.defaultDestination]
            }
        }
    }

    /// The draft and the preferences, which "reset everything" clears as well
    static let preferenceKeys = [
        AppConstants.Keys.quickPadDraft,
        AppConstants.Keys.monospaced,
        AppConstants.Keys.fontSize,
        AppConstants.Keys.windowTranslucent,
        AppConstants.Keys.popupTranslucent,
        AppConstants.Keys.showsDestinationInPopup,
        AppConstants.Keys.showsDestinationInWindow,
        AppConstants.Keys.popupWidth,
        AppConstants.Keys.popupHeight
    ]

    let defaults: UserDefaults
    /// Where AppKit keeps the size and place of the note window
    var windowFrameKey = "NSWindow Frame \(AppEnvironment.windowAutosaveName)"

    init(defaults: UserDefaults = AppEnvironment.defaults) {
        self.defaults = defaults
    }

    func reset(_ flag: Flag) {
        flag.keys.forEach(defaults.removeObject(forKey:))
    }

    func resetAllFlags() {
        Flag.allCases.forEach(reset)
    }

    /// The flags, the preferences, the draft and the window's size and place
    func resetEverything() {
        resetAllFlags()
        (Self.preferenceKeys + [windowFrameKey]).forEach(defaults.removeObject(forKey:))
    }

    /// What is stored now, in words
    func summary(of flag: Flag) -> String {
        switch flag {
        case .welcome:
            return defaults.bool(forKey: AppConstants.Keys.onboardingCompleted) ? "Seen" : "Not seen yet"
        case .shortcut:
            let verified = defaults.bool(forKey: AppConstants.Keys.shortcutVerified)
            let method = defaults.bool(forKey: AppConstants.Keys.useShortcutToSave) ? AppleNotesMethod.shortcut : .appleScript
            return "\(verified ? "Verified" : "Not verified") · sends with \(method.title)"
        case .permissions:
            let notes = remembered(AppConstants.Keys.notesPermission)
            let shortcuts = remembered(AppConstants.Keys.shortcutsPermission)
            return "Notes: \(notes) · Shortcuts: \(shortcuts)"
        case .destination:
            let id = defaults.string(forKey: AppConstants.Keys.defaultDestination) ?? ""
            return id.isEmpty ? "None chosen, the first is used" : id
        }
    }

    private func remembered(_ key: String) -> String {
        let value = defaults.string(forKey: key).flatMap(RememberedPermission.init(rawValue:)) ?? .unknown
        return value.rawValue
    }
}
#endif
