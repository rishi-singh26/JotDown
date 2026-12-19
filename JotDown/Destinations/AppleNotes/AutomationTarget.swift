//
//  AutomationTarget.swift
//  JotDown
//

import Foundation

/// An app JotDown controls with Apple events, and which the user has to allow
enum AutomationTarget: String, CaseIterable, Equatable {
    case notes
    case shortcutsEvents

    var bundleID: String {
        switch self {
        case .notes: "com.apple.Notes"
        case .shortcutsEvents: "com.apple.shortcuts.events"
        }
    }

    /// The name shown in System Settings under Automation
    var appName: String {
        switch self {
        case .notes: "Notes"
        case .shortcutsEvents: "Shortcuts Events"
        }
    }
}

/// What was last found out about a permission. Notes is mostly not running, so macOS can't answer
/// for it on demand; the last answer is kept instead
enum RememberedPermission: String {
    case unknown
    case allowed
    case denied

    /// Only a definite answer changes what is remembered
    func updated(by status: AutomationStatus) -> RememberedPermission {
        switch status {
        case .allowed: .allowed
        case .denied: .denied
        case .notDetermined, .targetNotRunning: self
        }
    }

    /// For a check, which asks the running app itself: "not asked" is an answer too, and it means
    /// the user has not allowed anything (or took it back), so nothing is remembered as allowed
    func checked(by status: AutomationStatus) -> RememberedPermission {
        switch status {
        case .allowed: .allowed
        case .denied: .denied
        case .notDetermined: .unknown
        case .targetNotRunning: self
        }
    }
}
