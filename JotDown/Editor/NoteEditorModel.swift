//
//  NoteEditorModel.swift
//  JotDown
//

import SwiftUI

/// State and logic of the note editor, shared by the popover and the window
@MainActor
final class NoteEditorModel: ObservableObject {
    @Published private(set) var status: StatusMessage = .readyToWrite
    @Published private(set) var isSaving = false

    /// Called when the user has to fix something before notes can be saved
    var presentRecovery: @MainActor (Recovery) -> Void

    private let settings: SettingsStore
    private let destinations: DestinationRegistry
    private let resetDelay: Duration
    private var resetTask: Task<Void, Never>?
    private var textAfterSave: String?

    init(
        settings: SettingsStore,
        destinations: DestinationRegistry,
        resetDelay: Duration = .seconds(2),
        presentRecovery: @escaping @MainActor (Recovery) -> Void = RecoveryAlert.show
    ) {
        self.settings = settings
        self.destinations = destinations
        self.resetDelay = resetDelay
        self.presentRecovery = presentRecovery
    }

    var destinationName: String { destinations.current.name }

    // MARK: - Saving
    func save() async {
        guard !isSaving else { return }

        let snapshot = settings.noteText
        let content = snapshot.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !content.isEmpty else {
            show(.nothingToSave)
            return
        }

        isSaving = true
        resetTask?.cancel()
        resetTask = nil
        status = .saving

        let destination = destinations.current
        do {
            let receipt = try await destination.save(Note(text: content, monospaced: settings.monospaced))
            if let warning = receipt.warning {
                show(.savedWithWarning(warning))
            } else {
                show(.saved(destination: destination.name))
            }
            let remaining = Self.remainingText(afterSaving: snapshot, from: settings.noteText)
            textAfterSave = remaining
            settings.noteText = remaining
            isSaving = false
        } catch DestinationError.actionRequired(let recovery) {
            isSaving = false
            show(.actionRequired(recovery.status))
            presentRecovery(recovery)
        } catch DestinationError.timedOut {
            isSaving = false
            show(.timedOut(destination: destination.name))
        } catch {
            isSaving = false
            print("Save failed: \(error)")
            show(.saveFailed(hint: destination.failureHint))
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
            self.status = self.idleStatus(for: self.settings.noteText)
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
}
