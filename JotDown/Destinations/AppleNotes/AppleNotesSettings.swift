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

    /// The last answer macOS gave for each app, as `RememberedPermission` raw values
    @AppStorage private var notesPermission: String
    @AppStorage private var shortcutsPermission: String

    /// The way notes are sent
    var method: AppleNotesMethod {
        get { useShortcutToSave ? .shortcut : .appleScript }
        set { useShortcutToSave = newValue == .shortcut }
    }

    func permission(for target: AutomationTarget) -> RememberedPermission {
        let raw = target == .notes ? notesPermission : shortcutsPermission
        return RememberedPermission(rawValue: raw) ?? .unknown
    }

    /// Remembers a definite answer; "not asked" and "not running" leave what was known.
    /// After a check, "not asked" is an answer as well and clears what was remembered
    func record(_ status: AutomationStatus, for target: AutomationTarget, afterCheck: Bool = false) {
        let known = permission(for: target)
        let updated = (afterCheck ? known.checked(by: status) : known.updated(by: status)).rawValue
        switch target {
        case .notes: if notesPermission != updated { notesPermission = updated }
        case .shortcutsEvents: if shortcutsPermission != updated { shortcutsPermission = updated }
        }
    }

    init(defaults: UserDefaults) {
        _isShortcutVerified = AppStorage(wrappedValue: false, AppConstants.Keys.shortcutVerified, store: defaults)
        _useShortcutToSave = AppStorage(wrappedValue: false, AppConstants.Keys.useShortcutToSave, store: defaults)
        _notesPermission = AppStorage(wrappedValue: RememberedPermission.unknown.rawValue, AppConstants.Keys.notesPermission, store: defaults)
        _shortcutsPermission = AppStorage(wrappedValue: RememberedPermission.unknown.rawValue, AppConstants.Keys.shortcutsPermission, store: defaults)
    }
}

/// The two ways to send a note to Apple Notes
enum AppleNotesMethod: String, CaseIterable {
    case appleScript
    case shortcut

    var title: String {
        switch self {
        case .appleScript: "AppleScript"
        case .shortcut: "Shortcuts"
        }
    }
}
