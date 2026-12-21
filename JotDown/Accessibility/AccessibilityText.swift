//
//  AccessibilityText.swift
//  JotDown
//

import Foundation
import KeyboardShortcuts

/// Everything which is spoken to VoiceOver users and not shown, kept here so it can be tested
enum AccessibilityText {
    // MARK: - Shortcuts
    private static let keyNames: [Character: String] = [
        "⌃": "Control", "⌥": "Option", "⇧": "Shift", "⌘": "Command",
        "⌫": "Delete", "⌦": "Forward Delete", "↩": "Return", "⇥": "Tab", "⎋": "Escape",
        "␣": "Space", " ": "Space",
        "←": "Left Arrow", "→": "Right Arrow", "↑": "Up Arrow", "↓": "Down Arrow",
        "⇞": "Page Up", "⇟": "Page Down", "↖": "Home", "↘": "End"
    ]

    /// "⌥⌘J" as "Option Command J"; the symbols are not read well
    static func spoken(shortcutSymbols symbols: String) -> String {
        symbols.map { keyNames[$0] ?? String($0) }.joined(separator: " ")
    }

    @MainActor
    static func spoken(shortcut: KeyboardShortcuts.Shortcut?) -> String {
        guard let shortcut else { return "none" }
        return spoken(shortcutSymbols: shortcut.description)
    }

    /// "Shortcut Command S"
    static func shortcutHint(_ symbols: String) -> String {
        "Shortcut \(spoken(shortcutSymbols: symbols))"
    }

    // MARK: - Editor
    static let copied = "Note copied"
    static let draftCleared = "Draft cleared"
    static let popupOpened = "JotDown popup"
    static let windowLabel = "JotDown window"
    static let statusItemLabel = AppConstants.appName
    static let statusItemHelp = "Opens the note popup"
    static let noteLabel = "Note"
    static let noteHelp = "Command S sends the note. Shift Command C copies it. Shift Command Delete clears the draft."

    /// What a banner says: the outcome, then what happened. It is the label of the banner's first button,
    /// because an announcement made as focus moves there is cut off by the button being read
    static func spoken(banner: EditorBanner) -> String {
        let parts = [banner.spokenPrefix, banner.title, banner.detail].compactMap { $0 }
        return parts.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ". ")) }.joined(separator: ". ") + "."
    }

    /// The button which takes the focus when a banner appears: the issue first, then the button, so the
    /// user hears what the button is for. VoiceOver reads a label before the role, which a hint is not
    static func firstButtonLabel(banner: EditorBanner, title: String) -> String {
        "\(spoken(banner: banner)) \(title)"
    }

    /// The status line and the count as one sentence
    static func statusSummary(status: String, count: String) -> String {
        "\(status). \(count)"
    }

    /// What the destination menu button currently holds
    static func destinationValue(location: String, method: String?) -> String {
        guard let method else { return location }
        return "\(location), sending with \(method)"
    }

    static func pinValue(isPinned: Bool) -> String { isPinned ? "On" : "Off" }

    /// Titles of the editor's "more" menu, without the keys, which VoiceOver reads as symbols.
    /// The main menu shows them
    enum EditorMenu {
        static let more = "More actions"
        static let keepOnTop = "Keep on Top"
        static let keepOnTopKeys = "⌘P"
        static let showPopup = "Show Popup"
        static let copyNote = "Copy Note"
        static let copyNoteKeys = "⇧⌘C"
        static let clearDraft = "Clear Draft…"
        static let clearDraftKeys = "⇧⌘⌫"
        static let settings = "Settings…"
        static let settingsKeys = "⌘,"
        static let checkForUpdates = "Check for Updates…"
        static let quitKeys = "⌘Q"

        static var allTitles: [String] {
            [more, keepOnTop, showPopup, copyNote, clearDraft, settings, checkForUpdates]
        }
    }

    // MARK: - Settings
    enum Hotkey {
        static let popup = "Show or hide the popup, shortcut"
        static let window = "Open the \(AppConstants.appName) window, shortcut"
    }

    static let needsAttention = "Needs your attention"

    static func needsAttention(row: String) -> String {
        row.isEmpty ? needsAttention : "\(row). \(needsAttention)"
    }

    static func settingsPane(_ title: String) -> String { "\(title) settings" }

    static func sliderValue(points: Double) -> String {
        "\(Int(points)) points"
    }

    /// "Medium width, tall height, 560 by 380 points"
    static func popupSize(width: String, height: String, widthPoints: Int, heightPoints: Int) -> String {
        "\(width.capitalized) width, \(height) height, \(widthPoints) by \(heightPoints) points"
    }

    static let shortcutNotVerifiedHint = "Verify the shortcut first"
    static let openLinkButton = "Open"
    static let opensInBrowser = "Opens in your browser"
    static let recorderHint = "Press the keys you want to use"
}
