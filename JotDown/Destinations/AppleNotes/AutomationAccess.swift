//
//  AutomationAccess.swift
//  JotDown
//

import Combine
import Foundation

/// What the user has allowed JotDown to control, shared by the settings and the welcome window.
/// Every definite answer is remembered, so the editor can warn without asking macOS again
@MainActor
final class AutomationAccess: ObservableObject {
    @Published private(set) var live: [AutomationTarget: AutomationStatus] = [:]
    @Published private(set) var requesting: Set<AutomationTarget> = []

    @Published private(set) var isChecking = false
    /// What the last check found out about the shortcut: nil before a check or when it could not be told
    @Published private(set) var shortcutFound: Bool?

    private let checker: any AutomationPermissionChecking
    private let shortcuts: any ShortcutLooking
    private let settings: AppleNotesSettings

    init(
        checker: any AutomationPermissionChecking = SystemAutomationPermission(),
        shortcuts: any ShortcutLooking = SystemShortcutLookup(),
        settings: AppleNotesSettings
    ) {
        self.checker = checker
        self.shortcuts = shortcuts
        self.settings = settings
        // Forgetting what was remembered changes what is shown, so the views which read this are told
        forgetting = settings.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.objectWillChange.send() }
    }

    private var forgetting: AnyCancellable?

    var isRequesting: Bool { !requesting.isEmpty }

    /// A fresh answer if macOS gave one, otherwise what was remembered
    func status(of target: AutomationTarget) -> AutomationStatus {
        let remembered = settings.permission(for: target)
        let fresh = live[target] ?? .targetNotRunning
        // Every definite answer is remembered at once, so one which no longer is was forgotten since,
        // for example by the developer reset, and is not trusted any more
        let isDefinite = fresh == .allowed || fresh == .denied
        if isDefinite && remembered != .unknown { return fresh }
        switch remembered {
        case .allowed: return .allowed
        case .denied: return .denied
        case .unknown: return isDefinite ? .targetNotRunning : fresh
        }
    }

    /// Asks macOS without prompting. An app which is not running cannot answer
    func refresh() async {
        for target in AutomationTarget.allCases {
            let status = await checker.status(bundleID: target.bundleID)
            live[target] = status
            settings.record(status, for: target)
        }
    }

    /// Looks up both permissions, starting the apps hidden if they are not running, and whether the
    /// shortcut is still there. Remembered answers follow what is found; it never asks the user.
    /// A shortcut which is gone is no longer verified
    func check() async {
        guard !isChecking, !isRequesting else { return }
        isChecking = true
        defer { isChecking = false }

        for target in AutomationTarget.allCases {
            let status = await checker.check(bundleID: target.bundleID)
            live[target] = status
            settings.record(status, for: target, afterCheck: true)
        }

        shortcutFound = await shortcuts.isInstalled(named: AppleNotesDestination.shortcutName)
        if shortcutFound == false {
            settings.isShortcutVerified = false
        }
    }

    /// Like `check()`, for one permission and without looking for the shortcut
    func check(_ target: AutomationTarget) async {
        guard !isChecking, !isRequesting else { return }
        isChecking = true
        defer { isChecking = false }

        let status = await checker.check(bundleID: target.bundleID)
        live[target] = status
        settings.record(status, for: target, afterCheck: true)
    }

    /// Starts the app if needed and lets macOS ask the user
    func request(_ target: AutomationTarget) async {
        guard !requesting.contains(target), !isChecking else { return }
        requesting.insert(target)
        let status = await checker.request(bundleID: target.bundleID)
        live[target] = status
        settings.record(status, for: target)
        requesting.remove(target)
    }
}
