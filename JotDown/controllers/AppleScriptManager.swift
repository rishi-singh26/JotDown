//
//  AppleScriptManager.swift
//  JotDown
//
//  Created by Rishi Singh on 19/06/25.
//

import Foundation

enum SaveResult: Equatable {
    case saved
    case savedAfterShortcutFailed
}

struct AppleScriptManager: Sendable {
    let runner: any ScriptRunning

    init(runner: any ScriptRunning = OSAScriptRunner()) {
        self.runner = runner
    }

    static let shortcutScript = OSAScriptRunner.readInputHandler + """
    on run argv
        set noteText to readInput()
        set shortcutName to item 1 of argv
        tell application "Shortcuts Events"
            run shortcut shortcutName with input noteText
        end tell
        return ""
    end run
    """

    static let notesScript = OSAScriptRunner.readInputHandler + """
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

    // MARK: - Save Note Flow
    /// Saves with the shortcut if asked to, falling back to AppleScript when the shortcut fails
    func saveNote(content: String, withShortcut: Bool, useMonoSpaced: Bool) async throws -> SaveResult {
        if withShortcut {
            do {
                try await runShortcut(with: content)
                return .saved
            } catch {
                print("Shortcut failed: \(error)")
                try await saveNoteWithAppleScript(content: content, useMonoSpaced: useMonoSpaced)
                return .savedAfterShortcutFailed
            }
        }

        try await saveNoteWithAppleScript(content: content, useMonoSpaced: useMonoSpaced)
        return .saved
    }

    // MARK: - Run Shortcut with input
    /// Saves a note to Apple Notes with the JotDown shortcut
    func runShortcut(with value: String) async throws {
        try await runner.run(Self.shortcutScript, arguments: [AppConstants.shortcutName], input: value)
    }

    // MARK: - Save to Apple Notes with AppleScript
    private func saveNoteWithAppleScript(content: String, useMonoSpaced: Bool) async throws {
        let body = "<div>\(Self.convertToNotesHTML(content, useMonoSpaced: useMonoSpaced))</div>"
        try await runner.run(Self.notesScript, arguments: [AppConstants.appName], input: body)
    }

    static func convertToNotesHTML(_ text: String, useMonoSpaced: Bool) -> String {
        let paragraphs = text.components(separatedBy: .newlines)
        let htmlParagraphs = paragraphs.map { line -> String in
            let escapedLine = line
                .replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;")
                .replacingOccurrences(of: "\t", with: "&nbsp;&nbsp;&nbsp;&nbsp;")
            return useMonoSpaced ? "<p><code>\(escapedLine)</code></p>" : "<p>\(escapedLine)</p>"
        }
        return htmlParagraphs.joined()
    }
}
