import XCTest
@testable import JotDown

/// Stands in for osascript, so tests never reach Notes or Shortcuts
final class FakeScriptRunner: ScriptRunning, @unchecked Sendable {
    struct Call {
        let script: String
        let arguments: [String]
        let input: String
    }

    private(set) var calls: [Call] = []
    var handler: (Call) async throws -> Void = { _ in }

    func run(_ script: String, arguments: [String], input: String) async throws -> String {
        let call = Call(script: script, arguments: arguments, input: input)
        calls.append(call)
        try await handler(call)
        return ""
    }
}

/// The app's settings backed by a throwaway `UserDefaults` suite
@MainActor
struct TestStore {
    let suiteName = "JotDownTests.\(UUID().uuidString)"
    let defaults: UserDefaults
    let settings: SettingsStore
    let notesSettings: AppleNotesSettings

    init() {
        defaults = UserDefaults(suiteName: suiteName)!
        settings = SettingsStore(defaults: defaults)
        notesSettings = AppleNotesSettings(defaults: defaults)
    }

    func remove() {
        defaults.removePersistentDomain(forName: suiteName)
    }
}

/// Answers for the permission checks, so tests never ask macOS
final class FakeAutomationChecker: AutomationPermissionChecking, @unchecked Sendable {
    var statuses: [String: AutomationStatus] = [:]
    var requestResults: [String: AutomationStatus] = [:]
    var checkResults: [String: AutomationStatus] = [:]
    var beforeRequest: (@Sendable () async -> Void)?
    var beforeCheck: (@Sendable () async -> Void)?
    private(set) var requested: [String] = []
    private(set) var checked: [String] = []

    func status(bundleID: String) async -> AutomationStatus {
        statuses[bundleID] ?? .targetNotRunning
    }

    func check(bundleID: String) async -> AutomationStatus {
        checked.append(bundleID)
        await beforeCheck?()
        return checkResults[bundleID] ?? .allowed
    }

    func request(bundleID: String) async -> AutomationStatus {
        requested.append(bundleID)
        await beforeRequest?()
        return requestResults[bundleID] ?? .allowed
    }
}

/// Says whether the shortcut exists, so tests never run the `shortcuts` command
final class FakeShortcutLookup: ShortcutLooking, @unchecked Sendable {
    /// nil: the shortcuts could not be listed
    var result: Bool? = true
    private(set) var asked: [String] = []

    func isInstalled(named name: String) async -> Bool? {
        asked.append(name)
        return result
    }
}

/// Holds a fake until the test lets it go; can be waited on by several callers
final class Gate: @unchecked Sendable {
    private let lock = NSLock()
    private var isOpen = false

    func open() {
        lock.lock(); isOpen = true; lock.unlock()
    }

    func wait() async {
        while true {
            lock.lock(); let open = isOpen; lock.unlock()
            if open { return }
            try? await Task.sleep(for: .milliseconds(5))
        }
    }
}
