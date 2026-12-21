//
//  AppleNotesDestination.swift
//  JotDown
//
//  Created by Rishi Singh on 19/06/25.
//

import Foundation
import Combine

/// Saves notes to Apple Notes, with AppleScript or with the JotDown shortcut
@MainActor
final class AppleNotesDestination: NoteDestination {
    nonisolated static let shortcutName = "JotDown Send to Notes"
    nonisolated static let shortcutURL = "https://www.icloud.com/shortcuts/d31dafba93f742e68c9ff15c18bc70bc"

    let id = "appleNotes"
    let name = "Notes"
    let displayName = "Apple Notes"
    let location = AppConstants.appName
    let symbolName = "note.text"
    let summary = "Notes are added to the \(AppConstants.appName) folder"
    static let notesBundleID = AutomationTarget.notes.bundleID
    let openAppBundleID: String? = AppleNotesDestination.notesBundleID

    let settings: AppleNotesSettings
    private let runner: any ScriptRunning

    init(settings: AppleNotesSettings, runner: any ScriptRunning = OSAScriptRunner()) {
        self.settings = settings
        self.runner = runner
    }

    nonisolated static let shortcutScript = OSAScriptRunner.readInputHandler + """
    on run argv
        set noteText to readInput()
        set shortcutName to item 1 of argv
        tell application "Shortcuts Events"
            run shortcut shortcutName with input noteText
        end tell
        return ""
    end run
    """

    nonisolated static let notesScript = OSAScriptRunner.readInputHandler + """
    on run argv
        set noteBody to readInput()
        set folderName to item 1 of argv
        tell application "Notes"
            if exists account "iCloud" then
                set targetAccount to account "iCloud"
            else
                set targetAccount to default account
            end if
            tell targetAccount
                if not (exists folder folderName) then make new folder with properties {name:folderName}
                make new note at folder folderName with properties {body:noteBody}
            end tell
        end tell
        return ""
    end run
    """

    // MARK: - Save methods
    var saveMethods: [SaveMethod] {
        AppleNotesMethod.allCases.map { SaveMethod(id: $0.rawValue, title: $0.title) }
    }

    var currentSaveMethodID: String? { settings.method.rawValue }

    /// The method, the verification and the remembered permissions all come from the settings
    var changes: AnyPublisher<Void, Never> { settings.objectWillChange.eraseToAnyPublisher() }

    func selectSaveMethod(id: String) {
        guard let method = AppleNotesMethod(rawValue: id) else { return }
        settings.method = method
    }

    /// Reads what was remembered, so the picker can answer at once and without running anything
    func readiness(ofMethod id: String) -> Recovery? {
        switch AppleNotesMethod(rawValue: id) {
        case .appleScript:
            return settings.permission(for: .notes) == .denied ? Self.permissionRecovery(for: .notes) : nil
        case .shortcut:
            if !settings.isShortcutVerified { return Self.installRecovery }
            return settings.permission(for: .shortcutsEvents) == .denied ? Self.permissionRecovery(for: .shortcutsEvents) : nil
        case nil:
            return nil
        }
    }

    // MARK: - Recovery
    static let automationSettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")

    /// The row of the settings which fixes the problem is named by `AutomationTarget.rawValue`
    static func permissionRecovery(for target: AutomationTarget) -> Recovery {
        let reason = switch target {
        case .notes: "to save with AppleScript"
        case .shortcutsEvents: "to send with the shortcut"
        }
        let name = target == .notes ? "Notes" : "Shortcuts"
        return Recovery(
            title: "Allow \(AppConstants.appName) to control \(name)",
            message: "\(AppConstants.appName) needs this \(reason). Allow it under Settings › Permissions.",
            statusText: "Allow \(name) in Settings",
            focus: target.rawValue
        )
    }

    /// The row of the settings with the shortcut's buttons
    static let shortcutFocus = "shortcut"

    static let installRecovery = Recovery(
        title: "The “\(shortcutName)” shortcut isn’t set up",
        message: "Add the shortcut and verify it under Settings › Saving. Until then \(AppConstants.appName) can’t send with Shortcuts.",
        statusText: "Set up the shortcut in Settings",
        focus: shortcutFocus
    )

    // MARK: - Save Note Flow
    /// Saves with the chosen method. A shortcut which fails for another reason than permission or
    /// a missing shortcut falls back to AppleScript
    func save(_ note: Note) async throws -> SaveReceipt {
        switch settings.method {
        case .appleScript:
            try await saveWithAppleScriptRecordingPermission(note)
            return SaveReceipt()
        case .shortcut:
            return try await saveWithShortcut(note)
        }
    }

    private func saveWithShortcut(_ note: Note) async throws -> SaveReceipt {
        do {
            try await runShortcut(with: note.text)
            settings.record(.allowed, for: .shortcutsEvents)
            return SaveReceipt()
        } catch ScriptError.timedOut {
            // The shortcut may still finish, so falling back could create the note twice
            throw DestinationError.timedOut
        } catch ScriptError.permissionDenied {
            settings.record(.denied, for: .shortcutsEvents)
            throw DestinationError.actionRequired(Self.permissionRecovery(for: .shortcutsEvents))
        } catch ScriptError.shortcutNotFound {
            settings.isShortcutVerified = false
            throw DestinationError.actionRequired(Self.installRecovery)
        } catch {
            print("Shortcut failed: \(error)")
            try await saveWithAppleScriptRecordingPermission(note)
            settings.isShortcutVerified = false
            return SaveReceipt(warning: "Saved directly. The Shortcut didn't respond")
        }
    }

    // MARK: - Run Shortcut with input
    /// Saves a note to Apple Notes with the JotDown shortcut
    func runShortcut(with value: String) async throws {
        try await runner.run(Self.shortcutScript, arguments: [Self.shortcutName], input: value)
    }

    // MARK: - Save to Apple Notes with AppleScript
    private func saveWithAppleScript(_ note: Note) async throws {
        // A long note takes a while to convert, which must not hold up the editor
        let body = await Task.detached(priority: .userInitiated) {
            "<div>\(AppleNotesHTML.convert(note.text, useMonoSpaced: note.monospaced))</div>"
        }.value
        try await runner.run(Self.notesScript, arguments: [AppConstants.appName], input: body)
    }

    private func saveWithAppleScriptRecordingPermission(_ note: Note) async throws {
        do {
            try await saveWithAppleScript(note)
            settings.record(.allowed, for: .notes)
        } catch ScriptError.permissionDenied {
            settings.record(.denied, for: .notes)
            throw DestinationError.actionRequired(Self.permissionRecovery(for: .notes))
        } catch ScriptError.timedOut {
            throw DestinationError.timedOut
        } catch ScriptError.failed(let message) {
            throw DestinationError.failed(message)
        } catch {
            throw DestinationError.failed("\(error)")
        }
    }
}
