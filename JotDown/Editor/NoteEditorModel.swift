//
//  NoteEditorModel.swift
//  JotDown
//

import SwiftUI
import AppKit

/// State and logic of the note editor, shared by the popover and the window
@MainActor
final class NoteEditorModel: ObservableObject {
    @Published private(set) var status: StatusMessage = .readyToWrite
    @Published private(set) var isSaving = false
    /// Set while something needs the user's attention before the draft can be sent
    @Published private(set) var banner: EditorBanner?

    private let settings: SettingsStore
    private let destinations: DestinationRegistry
    private let resetDelay: Duration
    private let pasteboard: NSPasteboard
    private let open: @MainActor (URL) -> Void
    private var resetTask: Task<Void, Never>?
    private var textAfterSave: String?

    init(
        settings: SettingsStore,
        destinations: DestinationRegistry,
        resetDelay: Duration = .seconds(2),
        pasteboard: NSPasteboard = .general,
        open: @escaping @MainActor (URL) -> Void = { NSWorkspace.shared.open($0) }
    ) {
        self.settings = settings
        self.destinations = destinations
        self.resetDelay = resetDelay
        self.pasteboard = pasteboard
        self.open = open
    }

    var destinationName: String { destinations.current.name }
    var destinationLocation: String { destinations.current.displayLocation }
    var destinationSymbol: String { destinations.current.symbolName }
    var destinationID: String { destinations.current.id }
    var destinationOptions: [any NoteDestination] { destinations.destinations }

    func selectDestination(id: String) {
        settings.defaultDestinationID = id
    }

    // MARK: - Saving
    func save() async {
        guard !isSaving else { return }
        banner = nil

        let snapshot = settings.noteText
        let content = snapshot.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !content.isEmpty else {
            show(.nothingToSave)
            return
        }

        let destination = destinations.current
        isSaving = true
        resetTask?.cancel()
        resetTask = nil
        status = .saving(destination: destination.name)

        do {
            let receipt = try await destination.save(Note(text: content, monospaced: settings.monospaced))
            if let warning = receipt.warning {
                show(.savedWithWarning(warning))
            } else {
                show(.saved(destination: destination.displayLocation))
            }
            let remaining = Self.remainingText(afterSaving: snapshot, from: settings.noteText)
            textAfterSave = remaining
            settings.noteText = remaining
            isSaving = false
        } catch DestinationError.actionRequired(let recovery) {
            isSaving = false
            show(.actionRequired, autoReset: false)
            banner = EditorBanner(
                kind: .warning,
                title: "Allow \(AppConstants.appName) to control \(destination.name)",
                detail: recovery.hint,
                actionTitle: "Open…",
                action: { [weak self] in
                    if let url = recovery.actionURL { self?.open(url) }
                }
            )
        } catch DestinationError.timedOut {
            isSaving = false
            show(.timedOut, autoReset: false)
            banner = EditorBanner(
                kind: .error,
                title: "\(destination.name) took too long",
                detail: "Check \(destination.name) before retrying.",
                actionTitle: "Open \(destination.name)",
                action: { [weak self] in self?.openApp(of: destination) }
            )
        } catch {
            isSaving = false
            print("Save failed: \(error)")
            show(.saveFailed, autoReset: false)
            banner = EditorBanner(
                kind: .error,
                title: "Couldn't save to \(destination.name)",
                detail: "Your draft is safe and still here.",
                actionTitle: "Try Again",
                action: { [weak self] in Task { await self?.save() } }
            )
        }
    }

    private func openApp(of destination: any NoteDestination) {
        guard let id = destination.openAppBundleID,
              let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return }
        open(url)
    }

    // MARK: - Editing
    func textDidChange(to text: String) {
        // A question about the draft is about the text as it was asked; typing withdraws it
        if banner?.kind == .confirm || (banner != nil && isBlank(text)) { banner = nil }
        guard !isSaving else { return }
        // Clearing the editor after a save must not replace the "Saved" message
        if resetTask != nil && (text.isEmpty || text == textAfterSave) { return }

        resetTask?.cancel()
        resetTask = nil
        status = idleStatus(for: text)
    }

    func copyNote() {
        guard !isBlank(settings.noteText) else { return }
        pasteboard.clearContents()
        pasteboard.setString(settings.noteText, forType: .string)
    }

    /// Asks inline, because an alert would close the popover
    func requestClearDraft() {
        guard !isSaving, !isBlank(settings.noteText) else { return }
        banner = EditorBanner(
            kind: .confirm,
            title: "Clear this draft?",
            detail: "This can't be undone.",
            actionTitle: "Clear",
            action: { [weak self] in self?.clearDraft() },
            secondaryTitle: "Cancel",
            secondaryAction: { [weak self] in self?.dismissBanner() }
        )
    }

    func clearDraft() {
        guard !isSaving else { return }
        banner = nil
        resetTask?.cancel()
        resetTask = nil
        textAfterSave = nil
        settings.noteText = ""
        status = .readyToWrite
    }

    func dismissBanner() {
        banner = nil
    }

    private func show(_ message: StatusMessage, autoReset: Bool = true) {
        resetTask?.cancel()
        resetTask = nil
        status = message
        guard autoReset else { return }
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

    private func isBlank(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: - Rules
    static func wordCount(of text: String) -> Int {
        text.components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .count
    }

    static func characterCount(of text: String) -> Int {
        text.count
    }

    /// "1 word", "29 words · 158 characters"
    static func countSummary(of text: String) -> String {
        let words = wordCount(of: text)
        let wordsText = words == 1 ? "1 word" : "\(words) words"
        guard words > 0 else { return wordsText }
        let characters = characterCount(of: text)
        return "\(wordsText) · \(characters) \(characters == 1 ? "character" : "characters")"
    }

    /// Removes the saved text while keeping anything typed after it
    static func remainingText(afterSaving saved: String, from current: String) -> String {
        guard current.hasPrefix(saved) else { return current }
        return String(current.dropFirst(saved.count))
    }
}
