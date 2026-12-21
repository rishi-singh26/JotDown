import XCTest
import KeyboardShortcuts
@testable import JotDown

@MainActor
final class AccessibilityTextTests: XCTestCase {
    // MARK: - Shortcuts
    func testModifiersAreSpokenAsWords() {
        XCTAssertEqual(AccessibilityText.spoken(shortcutSymbols: "⌥⌘J"), "Option Command J")
        XCTAssertEqual(AccessibilityText.spoken(shortcutSymbols: "⌃⇧⌘K"), "Control Shift Command K")
    }

    func testSpecialKeysAreSpokenAsWords() {
        XCTAssertEqual(AccessibilityText.spoken(shortcutSymbols: "⇧⌘⌫"), "Shift Command Delete")
        XCTAssertEqual(AccessibilityText.spoken(shortcutSymbols: "⌘↩"), "Command Return")
        XCTAssertEqual(AccessibilityText.spoken(shortcutSymbols: "⎋"), "Escape")
        XCTAssertEqual(AccessibilityText.spoken(shortcutSymbols: "⌘←"), "Command Left Arrow")
        XCTAssertEqual(AccessibilityText.spoken(shortcutSymbols: "⌘⇥"), "Command Tab")
        XCTAssertEqual(AccessibilityText.spoken(shortcutSymbols: "⌘⇞"), "Command Page Up")
    }

    func testPlainKeysAndPunctuationStayAsTheyAre() {
        XCTAssertEqual(AccessibilityText.spoken(shortcutSymbols: "⌘,"), "Command Comma")
        XCTAssertEqual(AccessibilityText.spoken(shortcutSymbols: "⌘/"), "Command Slash")
        XCTAssertEqual(AccessibilityText.spoken(shortcutSymbols: "F5"), "F5")
        XCTAssertEqual(AccessibilityText.spoken(shortcutSymbols: "⌘F12"), "Command F12")
        XCTAssertEqual(AccessibilityText.spoken(shortcutSymbols: "⌥Space"), "Option Space")
        XCTAssertEqual(AccessibilityText.spoken(shortcutSymbols: ""), "")
    }

    func testAShortcutIsSpokenFromItsKeys() {
        let shortcut = KeyboardShortcuts.Shortcut(.j, modifiers: [.command, .option])
        XCTAssertEqual(AccessibilityText.spoken(shortcut: shortcut), "Option Command J")
    }

    func testAKeyNamedByAWordIsNotSpelledOut() {
        XCTAssertEqual(AccessibilityText.spoken(shortcut: .init(.space, modifiers: [.option])), "Option Space")
        XCTAssertEqual(AccessibilityText.spoken(shortcut: .init(.f12, modifiers: [.command])), "Command F12")
    }

    func testNoShortcutIsSpokenAsNone() {
        XCTAssertEqual(AccessibilityText.spoken(shortcut: nil), "none")
    }

    func testShortcutHint() {
        XCTAssertEqual(AccessibilityText.shortcutHint("⌘S"), "Shortcut Command S")
    }

    // MARK: - Banners
    private func banner(secondary: String? = nil) -> EditorBanner {
        EditorBanner(
            kind: .error, title: "Couldn't save to Notes.", detail: "Your draft is safe and still here.",
            actionTitle: "Try Again", action: {},
            secondaryTitle: secondary, secondaryAction: secondary == nil ? nil : {}
        )
    }

    func testABannerIsSpokenAsItsTitleAndDetail() {
        XCTAssertEqual(
            AccessibilityText.spoken(banner: banner()),
            "Couldn't save to Notes. Your draft is safe and still here."
        )
    }

    func testTheOutcomeIsSpokenFirst() {
        var withOutcome = banner()
        withOutcome.spokenPrefix = "Save failed"
        XCTAssertEqual(
            AccessibilityText.spoken(banner: withOutcome),
            "Save failed. Couldn't save to Notes. Your draft is safe and still here."
        )
    }

    func testTheFirstButtonSpeaksTheIssueBeforeItsOwnName() {
        XCTAssertEqual(
            AccessibilityText.firstButtonLabel(banner: banner(), title: "Try Again"),
            "Couldn't save to Notes. Your draft is safe and still here. Try Again"
        )
    }

    // MARK: - Smaller pieces
    func testStatusSummaryJoinsStatusAndCount() {
        XCTAssertEqual(AccessibilityText.statusSummary(status: "Saved to Notes › JotDown", count: "3 words · 12 characters"),
                       "Saved to Notes › JotDown. 3 words · 12 characters")
    }

    func testDestinationValue() {
        XCTAssertEqual(AccessibilityText.destinationValue(location: "Notes › JotDown", method: nil), "Notes › JotDown")
        XCTAssertEqual(AccessibilityText.destinationValue(location: "Notes › JotDown", method: "Shortcut"),
                       "Notes › JotDown, sending with Shortcut")
    }

    func testPinValue() {
        XCTAssertEqual(AccessibilityText.pinValue(isPinned: true), "On")
        XCTAssertEqual(AccessibilityText.pinValue(isPinned: false), "Off")
    }

    func testSliderValueIsInPoints() {
        XCTAssertEqual(AccessibilityText.sliderValue(points: 16), "16 points")
    }

    func testNeedsAttentionNamesTheRow() {
        XCTAssertEqual(AccessibilityText.needsAttention(row: "Control Apple Notes"), "Control Apple Notes. Needs your attention")
        XCTAssertEqual(AccessibilityText.needsAttention(row: ""), "Needs your attention")
    }

    func testEveryPopupSizeHasItsOwnSpokenName() {
        let names = PopupHeight.allCases.flatMap { height in
            PopupWidth.allCases.map { width in
                AccessibilityText.popupSize(
                    width: width.rawValue, height: height.rawValue,
                    widthPoints: Int(width.points), heightPoints: Int(height.points)
                )
            }
        }
        XCTAssertEqual(Set(names).count, 9)
        XCTAssertTrue(names.contains("Compact width, short height, 480 by 360 points"))
    }

    // MARK: - Menu
    func testEditorMenuTitlesCarryNoKeySymbols() {
        let symbols = CharacterSet(charactersIn: "⌘⇧⌥⌃⌫")
        for title in AccessibilityText.EditorMenu.allTitles {
            XCTAssertNil(title.rangeOfCharacter(from: symbols), "“\(title)” has a key symbol, which VoiceOver reads badly")
            XCTAssertFalse(title.contains("  "), "“\(title)” has the gap which held the keys")
        }
    }

    func testEditorMenuKeysAreSpokenAsWords() {
        let keys = [
            AccessibilityText.EditorMenu.keepOnTopKeys, AccessibilityText.EditorMenu.copyNoteKeys,
            AccessibilityText.EditorMenu.clearDraftKeys, AccessibilityText.EditorMenu.settingsKeys,
            AccessibilityText.EditorMenu.quitKeys
        ]
        for key in keys {
            XCTAssertTrue(AccessibilityText.shortcutHint(key).contains("Command"), key)
        }
    }

    func testSendButtonLabelsFollowThePhase() {
        XCTAssertEqual(SendButton.accessibilityLabel(for: .idle), "Send")
        XCTAssertEqual(SendButton.accessibilityLabel(for: .sending), "Sending")
        XCTAssertEqual(SendButton.accessibilityLabel(for: .sent), "Sent")
    }

    func testTheFirstButtonIsTheSafeOneOfAQuestion() {
        XCTAssertEqual(banner(secondary: "Cancel").firstButtonTitle, "Cancel")
        XCTAssertTrue(banner(secondary: "Cancel").hasSecondary)
        XCTAssertEqual(banner().firstButtonTitle, "Try Again")
        XCTAssertFalse(banner().hasSecondary)
    }

    func testEachSegmentNamesItsSetting() {
        XCTAssertEqual(SegmentedPill<Bool>.accessibilityLabel(setting: "Popup background", option: "Solid"), "Popup background, Solid")
    }
}
