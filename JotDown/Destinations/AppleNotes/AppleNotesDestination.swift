//
//  AppleNotesDestination.swift
//  JotDown
//
//  Created by Rishi Singh on 19/06/25.
//

import Foundation

/// Saves notes to Apple Notes, with AppleScript or with the JotDown shortcut
@MainActor
final class AppleNotesDestination: NoteDestination {
    nonisolated static let shortcutName = "JotDown Send to Notes"
    nonisolated static let shortcutURL = "https://www.icloud.com/shortcuts/d31dafba93f742e68c9ff15c18bc70bc"

    let id = "appleNotes"
    let name = "Notes"
    let failureHint = "Try manual setup"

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

    static let permissionRecovery = Recovery(
        status: "Permission denied - Open System Settings",
        title: "Notes Permission Required",
        instructions: """
        To save notes, please grant permission:
        
        1. Open System Settings
        2. Go to Privacy & Security
        3. Click on "Automation"
        4. Find "\(AppConstants.appName)" in the list
        5. Allow "Notes" and "Shortcuts Events" Access
        
        Then try saving again.
        """,
        actionTitle: "Open System Settings",
        actionURL: URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")
    )

    // MARK: - Save Note Flow
    /// Saves with the shortcut if asked to, falling back to AppleScript when the shortcut fails
    func save(_ note: Note) async throws -> SaveReceipt {
        do {
            guard settings.useShortcutToSave else {
                try await saveWithAppleScript(note)
                return SaveReceipt()
            }

            do {
                try await runShortcut(with: note.text)
                return SaveReceipt()
            } catch ScriptError.timedOut {
                // The shortcut may still finish, so falling back could create the note twice
                throw ScriptError.timedOut
            } catch {
                print("Shortcut failed: \(error)")
                try await saveWithAppleScript(note)
                settings.isShortcutVerified = false
                return SaveReceipt(warning: "Saved (shortcut failed)")
            }
        } catch let error as ScriptError {
            throw Self.destinationError(for: error)
        }
    }

    // MARK: - Run Shortcut with input
    /// Saves a note to Apple Notes with the JotDown shortcut
    func runShortcut(with value: String) async throws {
        try await runner.run(Self.shortcutScript, arguments: [Self.shortcutName], input: value)
    }

    // MARK: - Save to Apple Notes with AppleScript
    private func saveWithAppleScript(_ note: Note) async throws {
        let body = "<div>\(AppleNotesHTML.convert(note.text, useMonoSpaced: note.monospaced))</div>"
        try await runner.run(Self.notesScript, arguments: [AppConstants.appName], input: body)
    }

    private static func destinationError(for error: ScriptError) -> DestinationError {
        switch error {
        case .permissionDenied: .actionRequired(permissionRecovery)
        case .timedOut: .timedOut
        case .failed(let message): .failed(message)
        }
    }
}
