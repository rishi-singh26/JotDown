//
//  WelcomeModel.swift
//  JotDown
//

import AppKit
import Combine
import ServiceManagement

/// The pages of the welcome window, in order
enum WelcomeStep: Int, CaseIterable {
    case welcome
    case notes
    case shortcut
    case finish

    var title: String {
        switch self {
        case .welcome: "Welcome to \(AppConstants.appName)"
        case .notes: "Allow Apple Notes"
        case .shortcut: "Shortcut (optional)"
        case .finish: "Shortcuts and finish"
        }
    }

    var number: Int { rawValue + 1 }
}

/// What the VoiceOver cursor can be sent to
enum WelcomeFocus: Hashable {
    case title
    case permission(AutomationTarget)
    case verification
}

/// Asks for the focus to move. Each one is new, so asking for the same place twice moves it twice
struct WelcomeFocusRequest: Equatable {
    let id: Int
    let focus: WelcomeFocus
}

/// Whether a note can be saved with the chosen method
enum WelcomeSavingState: Equatable {
    case ready(AppleNotesMethod)
    /// macOS has not been asked yet, and asks at the first save
    case willAsk
    case blocked(AutomationTarget)

    var message: String {
        switch self {
        case .ready(let method): "Ready to save to Apple Notes with \(method.title)."
        case .willAsk: "Not allowed yet. macOS asks the first time you save."
        case .blocked(.notes): "Notes can’t be saved yet. Allow Notes in step 2, or in Settings under Permissions."
        case .blocked(.shortcutsEvents): "Notes can’t be saved yet. Allow Shortcuts Events in step 3, or in Settings under Permissions."
        }
    }
}

/// Where the user is in the welcome and what has been set up so far
@MainActor
final class WelcomeModel: ObservableObject {
    @Published private(set) var step = WelcomeStep.welcome
    @Published private(set) var focusRequest: WelcomeFocusRequest?
    /// Permissions for which the app could not be asked the last time, with the status it had then
    @Published private var couldNotAsk: [AutomationTarget: AutomationStatus] = [:]
    @Published private(set) var isShortcutAdded = false

    let settings: AppleNotesSettings
    let access: AutomationAccess
    let verifier: ShortcutVerifier
    let launchAtLogin: LaunchAtLoginManager

    private let shortcuts: any ShortcutLooking
    private let announcer: any Announcing
    private let open: @MainActor (URL) -> Void
    /// Brings the window back after a macOS prompt
    var bringForward: @MainActor () -> Void = {}
    /// Set when the window closes; nothing is said or moved afterwards
    var isClosed = false

    private var awaitsPrivacySettings = false
    private var awaitsShortcut = false
    private var forwarding: Set<AnyCancellable> = []

    init(
        destination: AppleNotesDestination,
        checker: any AutomationPermissionChecking = SystemAutomationPermission(),
        shortcuts: any ShortcutLooking = SystemShortcutLookup(),
        loginService: any LoginItemService = SMAppService.mainApp,
        announcer: any Announcing = SystemAnnouncer(),
        open: @escaping @MainActor (URL) -> Void = { NSWorkspace.shared.open($0) }
    ) {
        settings = destination.settings
        access = AutomationAccess(checker: checker, shortcuts: shortcuts, settings: destination.settings)
        verifier = ShortcutVerifier(destination: destination)
        launchAtLogin = LaunchAtLoginManager(service: loginService)
        self.shortcuts = shortcuts
        self.announcer = announcer
        self.open = open

        [
            access.objectWillChange.eraseToAnyPublisher(),
            verifier.objectWillChange.eraseToAnyPublisher(),
            launchAtLogin.objectWillChange.eraseToAnyPublisher(),
            settings.objectWillChange.eraseToAnyPublisher()
        ].forEach { publisher in
            publisher.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &forwarding)
        }
    }

    // MARK: - Pages
    var isFirstStep: Bool { step == WelcomeStep.allCases.first }
    var isLastStep: Bool { step == WelcomeStep.allCases.last }

    func next() { go(to: step.rawValue + 1) }
    func back() { go(to: step.rawValue - 1) }

    private func go(to index: Int) {
        guard let new = WelcomeStep(rawValue: index) else { return }
        step = new
        requestFocus(.title)
    }

    func requestFocus(_ focus: WelcomeFocus) {
        focusRequest = WelcomeFocusRequest(id: (focusRequest?.id ?? 0) + 1, focus: focus)
    }

    var titleLabel: String {
        var notice: String?
        if step == .shortcut || step == .finish, case .blocked = savingState { notice = savingState.message }
        return AccessibilityText.Welcome.title(
            step: step.number, of: WelcomeStep.allCases.count, title: step.title, notice: notice
        )
    }

    // MARK: - State
    var savingState: WelcomeSavingState {
        let method = settings.method
        let target: AutomationTarget = method == .appleScript ? .notes : .shortcutsEvents
        switch access.status(of: target) {
        case .allowed: return .ready(method)
        case .denied: return .blocked(target)
        case .notDetermined, .targetNotRunning: return .willAsk
        }
    }

    /// Permission requests and the verification take turns: a request quits the app it started,
    /// which the shortcut may still be using
    var isBusy: Bool { access.isRequesting || access.isChecking || verifier.isVerifying }

    /// Only while nothing has changed since, such as the user allowing it in Settings
    private func failedToAsk(_ target: AutomationTarget) -> Bool {
        couldNotAsk[target] == access.status(of: target)
    }

    /// The badge of a permission
    func statusTitle(of target: AutomationTarget) -> String {
        if failedToAsk(target) { return "Couldn’t ask" }
        switch access.status(of: target) {
        case .allowed: return "Allowed"
        case .denied: return "Not allowed"
        case .notDetermined, .targetNotRunning: return "Not asked"
        }
    }

    /// The badge read out, with what it is about
    func statusLabel(of target: AutomationTarget) -> String {
        if failedToAsk(target) { return "Couldn’t ask \(target.appName). Try again." }
        let label = "\(target.appName): \(statusTitle(of: target))"
        if savingState == .blocked(target) { return "\(label). \(savingState.message)" }
        return label
    }

    var verificationTitle: String {
        if verifier.isVerifying { return "Verifying…" }
        if settings.isShortcutVerified { return "Verified" }
        return verifier.failure == nil ? "Not verified" : "Failed"
    }

    var verificationFailure: String? {
        // Settings may have verified it since this window's attempt failed
        guard !settings.isShortcutVerified else { return nil }
        return switch verifier.failure {
        case nil: nil
        case .permission: "Shortcuts Events is not allowed. Allow it in the first part of this step."
        case .notFound: "The shortcut was not found. Add it, and keep its name."
        case .timedOut: "The shortcut did not finish in time. Check the Shortcuts app for a question, then try again."
        case .other: "The shortcut did not run. Check that its name has not been changed."
        }
    }

    var verificationLabel: String {
        if let verificationFailure, !verifier.isVerifying { return "Verification failed: \(verificationFailure)" }
        return "Shortcut: \(verificationTitle)"
    }

    // MARK: - Permissions
    func allow(_ target: AutomationTarget) async {
        guard !isBusy else { return }
        couldNotAsk[target] = nil
        await access.request(target)
        guard !isClosed else { return }
        noteWhetherAsked(target)
        bringForward()
        report(.permission(target), saying: statusLabel(of: target))
    }

    func checkAgain(_ target: AutomationTarget) async {
        guard !isBusy else { return }
        couldNotAsk[target] = nil
        await access.check(target)
        guard !isClosed else { return }
        noteWhetherAsked(target)
        report(.permission(target), saying: statusLabel(of: target))
    }

    func openPrivacySettings() {
        guard let url = AppleNotesDestination.automationSettingsURL else { return }
        awaitsPrivacySettings = true
        open(url)
    }

    private func noteWhetherAsked(_ target: AutomationTarget) {
        if access.live[target] == .targetNotRunning { couldNotAsk[target] = access.status(of: target) }
    }

    // MARK: - Shortcut
    func addShortcut() {
        guard let url = URL(string: AppleNotesDestination.shortcutURL) else { return }
        awaitsShortcut = true
        open(url)
    }

    func verify() async {
        guard !isBusy else { return }
        await verifier.verify()
        await access.refresh()
        guard !isClosed else { return }
        if settings.isShortcutVerified {
            isShortcutAdded = true
            couldNotAsk[.shortcutsEvents] = nil
        }
        report(.verification, saying: verificationLabel)
    }

    /// Shortcuts can only be chosen once it is verified
    func select(_ method: AppleNotesMethod) {
        guard method == .appleScript || settings.isShortcutVerified else { return }
        settings.method = method
    }

    // MARK: - Coming back
    func refresh() async {
        launchAtLogin.refresh()
        await access.refresh()
    }

    /// The user may have allowed an app, added the shortcut or approved the login item elsewhere
    func appBecameActive() async {
        guard !isClosed else { return }
        // Noted first: a running app already answers `refresh()`
        let denied = AutomationTarget.allCases.filter { access.status(of: $0) == .denied }
        await refresh()
        await recheckAfterPrivacySettings()
        guard !isClosed else { return }
        // Their "Privacy Settings…" button is gone, so the focus needs a new place
        for target in denied where access.status(of: target) != .denied {
            report(.permission(target), saying: statusLabel(of: target))
        }
        await lookForShortcut()
    }

    /// An app which is not running cannot answer `refresh()`, so a remembered "denied" would stay
    private func recheckAfterPrivacySettings() async {
        guard awaitsPrivacySettings, !isBusy else { return }
        awaitsPrivacySettings = false
        for target in AutomationTarget.allCases where access.status(of: target) == .denied {
            await access.check(target)
            guard !isClosed else { return }
        }
    }

    private func lookForShortcut() async {
        guard awaitsShortcut else { return }
        let found = await shortcuts.isInstalled(named: AppleNotesDestination.shortcutName)
        guard found == true, awaitsShortcut, !isClosed else { return }
        awaitsShortcut = false
        isShortcutAdded = true
        announcer.announce(AccessibilityText.Welcome.shortcutAdded)
    }

    /// Moves the focus to the result when its row is on the page; says it otherwise.
    /// Never both, as the announcement would be cut off by the focused element being read
    private func report(_ focus: WelcomeFocus, saying text: String) {
        if isOnPage(focus) {
            requestFocus(focus)
        } else {
            announcer.announce(text)
        }
    }

    private func isOnPage(_ focus: WelcomeFocus) -> Bool {
        switch focus {
        case .title: true
        case .permission(.notes): step == .notes
        case .permission(.shortcutsEvents), .verification: step == .shortcut
        }
    }
}
