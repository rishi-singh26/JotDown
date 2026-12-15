//
//  NoteEditorModel.swift
//  JotDown
//

import SwiftUI

enum StatusMessage: String {
    case readyToWrite = "Ready to write..."
    case typing = "Typing..."
    case nothingToSave = "Nothing to save"
    case saving = "Saving..."
    case savedToNotes = "Saved to Notes!"
    case savedShortcutFailed = "Saved (shortcut failed)"
    case saveFailed = "Save failed - Try manual setup"
    case permissionDenied = "Permission denied - Open System Settings"

    var color: Color {
        switch self {
        case .readyToWrite: .secondary
        case .typing, .saving: .blue
        case .savedToNotes: .green
        case .nothingToSave, .savedShortcutFailed: .orange
        case .saveFailed, .permissionDenied: .red
        }
    }
}

/// State and logic of the note editor, shared by the popover and the window
@MainActor
final class NoteEditorModel: ObservableObject {
    static let shared = NoteEditorModel(controller: .shared)

    @Published private(set) var status: StatusMessage = .readyToWrite
    @Published private(set) var isSaving = false

    /// Called when macOS refuses access to Notes
    var onPermissionDenied: @MainActor () -> Void

    private let controller: AppController
    private let scripts: AppleScriptManager
    private let resetDelay: Duration
    private var resetTask: Task<Void, Never>?
    private var textAfterSave: String?

    init(
        controller: AppController,
        scripts: AppleScriptManager = AppleScriptManager(),
        resetDelay: Duration = .seconds(2),
        onPermissionDenied: @escaping @MainActor () -> Void = NoteEditorModel.showPermissionInstructions
    ) {
        self.controller = controller
        self.scripts = scripts
        self.resetDelay = resetDelay
        self.onPermissionDenied = onPermissionDenied
    }

    // MARK: - Saving
    func save() async {
        guard !isSaving else { return }

        let snapshot = controller.noteText
        let content = snapshot.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !content.isEmpty else {
            show(.nothingToSave)
            return
        }

        isSaving = true
        resetTask?.cancel()
        resetTask = nil
        status = .saving

        do {
            let result = try await scripts.saveNote(
                content: content,
                withShortcut: controller.useShortcutToSave,
                useMonoSpaced: controller.monospaced
            )
            if result == .savedAfterShortcutFailed {
                controller.isShortcutVerified = false
                show(.savedShortcutFailed)
            } else {
                show(.savedToNotes)
            }
            let remaining = Self.remainingText(afterSaving: snapshot, from: controller.noteText)
            textAfterSave = remaining
            controller.noteText = remaining
            isSaving = false
        } catch ScriptError.permissionDenied {
            isSaving = false
            show(.permissionDenied)
            onPermissionDenied()
        } catch {
            isSaving = false
            print("Save failed: \(error)")
            show(.saveFailed)
        }
    }

    // MARK: - Editing
    func textDidChange(to text: String) {
        guard !isSaving else { return }
        // Clearing the editor after a save must not replace the "Saved" message
        if resetTask != nil && (text.isEmpty || text == textAfterSave) { return }

        resetTask?.cancel()
        resetTask = nil
        status = idleStatus(for: text)
    }

    private func show(_ message: StatusMessage) {
        resetTask?.cancel()
        status = message
        resetTask = Task { [weak self, resetDelay] in
            try? await Task.sleep(for: resetDelay)
            guard !Task.isCancelled, let self else { return }
            self.resetTask = nil
            self.status = self.idleStatus(for: self.controller.noteText)
        }
    }

    private func idleStatus(for text: String) -> StatusMessage {
        Self.wordCount(of: text) == 0 ? .readyToWrite : .typing
    }

    // MARK: - Rules
    static func wordCount(of text: String) -> Int {
        text.components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .count
    }

    /// Only follow the text to the bottom when a line was added at the end
    static func shouldScrollToEnd(from oldText: String, to newText: String) -> Bool {
        newText != oldText && newText.hasPrefix(oldText) && newText.hasSuffix("\n")
    }

    /// Removes the saved text while keeping anything typed after it
    static func remainingText(afterSaving saved: String, from current: String) -> String {
        guard current.hasPrefix(saved) else { return current }
        return String(current.dropFirst(saved.count))
    }

    // MARK: - Permission
    static func showPermissionInstructions() {
        let alert = NSAlert()
        alert.messageText = "Notes Permission Required"
        alert.informativeText = """
        To save notes, please grant permission:
        
        1. Open System Settings
        2. Go to Privacy & Security
        3. Click on "Automation"
        4. Find "\(AppConstants.appName)" in the list
        5. Check the box next to "Notes"
        
        Then try saving again.
        """
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "OK")

        if alert.runModal() == .alertFirstButtonReturn {
            // Open System Settings to Privacy & Security
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
                NSWorkspace.shared.open(url)
            }
        }
    }
}
