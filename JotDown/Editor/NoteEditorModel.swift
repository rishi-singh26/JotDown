//
//  NoteEditorModel.swift
//  JotDown
//

import SwiftUI
import AppKit
import Combine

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
    private let announcer: any Announcing
    /// Whether a banner can be seen, and so take the VoiceOver focus. Set by the app
    var isEditorVisible: @MainActor () -> Bool = { true }
    /// Opens the settings where `Recovery.focus` can be fixed. Set by the app, which owns the windows
    var openDestinationSettings: @MainActor (_ focus: String?) -> Void = { _ in }
    private var resetTask: Task<Void, Never>?
    private var destinationChanges: [AnyCancellable] = []
    private var textAfterSave: String?

    init(
        settings: SettingsStore,
        destinations: DestinationRegistry,
        resetDelay: Duration = .seconds(2),
        pasteboard: NSPasteboard = .general,
        open: @escaping @MainActor (URL) -> Void = { NSWorkspace.shared.open($0) },
        announcer: any Announcing = SystemAnnouncer()
    ) {
        self.settings = settings
        self.destinations = destinations
        self.resetDelay = resetDelay
        self.pasteboard = pasteboard
        self.open = open
        self.announcer = announcer

        // What the settings change about a destination, such as how it sends, shows in the pill too
        destinationChanges = destinations.destinations.map { destination in
            // Settings announce a change before it happens, so the view is told once it has
            destination.changes
                .receive(on: DispatchQueue.main)
                .sink { [weak self] in self?.objectWillChange.send() }
        }
    }

    var destinationName: String { destinations.current.name }
    var destinationLocation: String { destinations.current.displayLocation }
    var destinationSymbol: String { destinations.current.symbolName }
    var destinationID: String { destinations.current.id }
    var destinationOptions: [any NoteDestination] { destinations.destinations }

    func selectDestination(id: String) {
        settings.defaultDestinationID = id
    }

    // MARK: - Save methods
    var saveMethods: [SaveMethod] { destinations.current.saveMethods }
    var currentSaveMethodID: String? { destinations.current.currentSaveMethodID }
    var currentMethodTitle: String? { saveMethods.first { $0.id == currentSaveMethodID }?.title }

    /// Switches to a method which can be used as far as is known. Otherwise the choice stays as it was and
    /// the settings open where the problem can be fixed. Nothing is run to find out
    func selectSaveMethod(id: String) {
        let destination = destinations.current
        if let recovery = destination.readiness(ofMethod: id) {
            show(.attention(recovery.statusText))
            openDestinationSettings(recovery.focus)
            return
        }
        destination.selectSaveMethod(id: id)
        objectWillChange.send()
    }

    /// Says what is missing in the status bar and above it, with a button to the settings which fix it
    private func askToFix(_ recovery: Recovery) {
        show(.attention(recovery.statusText), autoReset: false, announce: false)
        present(EditorBanner(
            kind: .warning,
            title: recovery.title,
            detail: recovery.message,
            actionTitle: "Open Settings",
            action: { [weak self] in self?.openDestinationSettings(recovery.focus) }
        ), spokenPrefix: recovery.statusText)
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

        // Nothing is checked beforehand: a remembered "denied" may be out of date, as the user can allow the
        // app in System Settings at any time. The destination reports what is really missing
        let destination = destinations.current

        isSaving = true
        resetTask?.cancel()
        resetTask = nil
        status = .saving(destination: destination.name)
        announcer.announce(status.text)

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
            askToFix(recovery)
        } catch DestinationError.timedOut {
            isSaving = false
            show(.timedOut, autoReset: false, announce: false)
            present(EditorBanner(
                kind: .error,
                title: "\(destination.name) took too long",
                detail: "Check \(destination.name) before retrying.",
                actionTitle: "Open \(destination.name)",
                action: { [weak self] in self?.openApp(of: destination) }
            ), spokenPrefix: StatusMessage.timedOut.text)
        } catch {
            isSaving = false
            print("Save failed: \(error)")
            show(.saveFailed, autoReset: false, announce: false)
            present(EditorBanner(
                kind: .error,
                title: "Couldn't save to \(destination.name)",
                detail: "Your draft is safe and still here.",
                actionTitle: "Try Again",
                action: { [weak self] in Task { await self?.save() } }
            ), spokenPrefix: StatusMessage.saveFailed.text)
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
        announcer.announce(AccessibilityText.copied)
    }

    /// Asks inline, because an alert would close the popover
    func requestClearDraft() {
        guard !isSaving, !isBlank(settings.noteText) else { return }
        present(EditorBanner(
            kind: .confirm,
            title: "Clear this draft?",
            detail: "This can't be undone.",
            actionTitle: "Clear",
            action: { [weak self] in self?.clearDraft() },
            secondaryTitle: "Cancel",
            secondaryAction: { [weak self] in self?.dismissBanner() }
        ))
    }

    func clearDraft() {
        guard !isSaving else { return }
        banner = nil
        resetTask?.cancel()
        resetTask = nil
        textAfterSave = nil
        settings.noteText = ""
        status = .readyToWrite
        announcer.announce(AccessibilityText.draftCleared)
    }

    func dismissBanner() {
        banner = nil
    }

    /// The editor was shown again: a banner which appeared while it was hidden has not been read
    func repeatBanner() {
        banner?.id = UUID()
    }

    /// Shows a banner. It takes the VoiceOver focus and reads itself, so it is only announced when
    /// there is no editor on screen for it to do that in
    private func present(_ banner: EditorBanner, spokenPrefix: String? = nil) {
        var banner = banner
        banner.spokenPrefix = spokenPrefix
        self.banner = banner
        if !isEditorVisible() { announcer.announce(AccessibilityText.spoken(banner: banner)) }
    }

    private func show(_ message: StatusMessage, autoReset: Bool = true, announce: Bool = true) {
        resetTask?.cancel()
        resetTask = nil
        status = message
        if announce, let spoken = message.announcement { announcer.announce(spoken) }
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
