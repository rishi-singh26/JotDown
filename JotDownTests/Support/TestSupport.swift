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
