import XCTest
import SwiftUI
@testable import JotDown

/// Runs the editor's text view and coordinator without a window
@MainActor
final class NoteTextViewTests: XCTestCase {
    private final class Box { var text: String; init(_ text: String) { self.text = text } }

    private struct Editor {
        let view: NoteNSTextView
        let coordinator: NoteTextView.Coordinator
        let box: Box
    }

    private func makeEditor(_ text: String) -> Editor {
        let box = Box(text)
        let parent = NoteTextView(text: Binding(get: { box.text }, set: { box.text = $0 }), fontSize: 15, monospaced: false)
        let coordinator = parent.makeCoordinator()
        let view = NoteNSTextView(frame: NSRect(x: 0, y: 0, width: 300, height: 200))
        view.isRichText = false
        view.allowsUndo = true
        view.delegate = coordinator
        coordinator.isUpdating = true
        view.string = text
        coordinator.restyle(view)
        coordinator.isUpdating = false
        return Editor(view: view, coordinator: coordinator, box: box)
    }

    /// Every character has the look a full restyle would give it
    private func assertFullyStyled(_ view: NSTextView, file: StaticString = #filePath, line: UInt = #line) {
        guard let storage = view.textStorage else { return XCTFail("No text storage", file: file, line: line) }
        let layout = NoteTextStyler.titleLayout(in: view.string)
        let titleFont = NoteTextStyler.titleAttributes(size: 15, monospaced: false)[.font] as? NSFont
        let bodyFont = NoteTextStyler.bodyAttributes(size: 15, monospaced: false)[.font] as? NSFont
        for index in 0..<storage.length {
            let font = storage.attribute(.font, at: index, effectiveRange: nil) as? NSFont
            let expected = NSLocationInRange(index, layout.paragraph) ? titleFont : bodyFont
            XCTAssertEqual(font, expected, "Wrong look at \(index) in “\(view.string)”", file: file, line: line)
        }
    }

    // MARK: - Incremental restyling
    func testTypingInTheTitle() {
        let editor = makeEditor("Title\nBody")
        editor.view.setSelectedRange(NSRange(location: 5, length: 0))
        editor.view.insertText("s", replacementRange: NSRange(location: NSNotFound, length: 0))
        XCTAssertEqual(editor.box.text, "Titles\nBody")
        assertFullyStyled(editor.view)
    }

    func testReturnInTheMiddleOfTheTitle() {
        let editor = makeEditor("Title here\nBody")
        editor.view.setSelectedRange(NSRange(location: 5, length: 0))
        editor.view.insertNewline(nil)
        assertFullyStyled(editor.view)
    }

    func testDeletingTheLineBreakAfterTheTitle() {
        let editor = makeEditor("Title\nBody")
        editor.view.setSelectedRange(NSRange(location: 6, length: 0))
        editor.view.deleteBackward(nil)
        XCTAssertEqual(editor.box.text, "TitleBody")
        assertFullyStyled(editor.view)
    }

    func testPastingSeveralLinesIntoTheTitle() {
        let editor = makeEditor("Title\nBody\nMore")
        editor.view.insertText("a\nb\nc", replacementRange: NSRange(location: 2, length: 0))
        assertFullyStyled(editor.view)
    }

    func testAppendingAtTheEnd() {
        let editor = makeEditor("Title\nBody")
        editor.view.setSelectedRange(NSRange(location: 10, length: 0))
        editor.view.insertText("\nNext line", replacementRange: NSRange(location: NSNotFound, length: 0))
        assertFullyStyled(editor.view)
    }

    func testReplacingTheWholeTextStaysStyled() {
        let editor = makeEditor("Title\nBody")
        editor.view.insertText("New title\nNew body", replacementRange: NSRange(location: 0, length: 10))
        assertFullyStyled(editor.view)
    }

    // MARK: - Composition
    func testCommitCompositionMakesMarkedTextPartOfTheNote() {
        let editor = makeEditor("Hi ")
        editor.view.setSelectedRange(NSRange(location: 3, length: 0))
        editor.view.setMarkedText("にほん", selectedRange: NSRange(location: 3, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0))
        XCTAssertTrue(editor.view.hasMarkedText())
        XCTAssertEqual(editor.box.text, "Hi ", "Composed text is not part of the draft yet")

        editor.view.commitComposition()

        XCTAssertFalse(editor.view.hasMarkedText())
        XCTAssertEqual(editor.box.text, "Hi にほん")
        assertFullyStyled(editor.view)
    }

    func testCommitCompositionWithoutMarkedTextDoesNothing() {
        let editor = makeEditor("Hi")
        editor.view.commitComposition()
        XCTAssertEqual(editor.box.text, "Hi")
    }

    // MARK: - Scrolling under the top bar
    func testKeepingTheCaretVisibleKeepsTextKit2AndClearsTheBar() {
        let scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: 300, height: 200))
        let view = NoteNSTextView(frame: NSRect(x: 0, y: 0, width: 300, height: 200))
        view.isVerticallyResizable = true
        view.autoresizingMask = [.width]
        view.textContainerInset = NSSize(width: 0, height: 10)
        view.topInset = 60
        scrollView.automaticallyAdjustsContentInsets = false
        scrollView.contentInsets = NSEdgeInsets(top: 60, left: 0, bottom: 0, right: 0)
        scrollView.documentView = view
        view.string = (1...60).map { "Line \($0)" }.joined(separator: "\n")
        XCTAssertNotNil(view.textLayoutManager, "The editor is a TextKit 2 view")

        // Scrolled down, then the caret moves to the first line
        scrollView.contentView.scroll(to: NSPoint(x: 0, y: 600))
        view.scrollRangeToVisible(NSRange(location: 0, length: 0))

        XCTAssertNotNil(view.textLayoutManager, "scrollRangeToVisible must not switch to TextKit 1")
        // The first line is below the bar: nothing of the document is scrolled past the bar's height
        XCTAssertLessThanOrEqual(scrollView.contentView.bounds.origin.y, -60 + 10 + 1)
    }

    // MARK: - VoiceOver
    func testTheTextViewIsNamedAndExplained() {
        let editor = makeEditor("")
        NoteTextView.configureAccessibility(of: editor.view, placeholder: "Jot something down…")
        XCTAssertEqual(editor.view.accessibilityLabel(), "Note")
        XCTAssertEqual(editor.view.accessibilityHelp(), AccessibilityText.noteHelp)
        XCTAssertEqual(editor.view.accessibilityPlaceholderValue(), "Jot something down…")
    }

    func testThePlaceholderFollowsTheEditor() {
        let editor = makeEditor("")
        NoteTextView.configureAccessibility(of: editor.view, placeholder: "Jot something down…")
        NoteTextView.configureAccessibility(of: editor.view, placeholder: "Sent. What's next?")
        XCTAssertEqual(editor.view.accessibilityPlaceholderValue(), "Sent. What's next?")
        NoteTextView.configureAccessibility(of: editor.view, placeholder: "")
        XCTAssertNil(editor.view.accessibilityPlaceholderValue())
    }

    func testFocusReturnsToTheEditorInAWindow() throws {
        let editor = makeEditor("note")
        let other = NSTextField(frame: NSRect(x: 0, y: 0, width: 100, height: 20))
        let content = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        let nested = NSView(frame: content.bounds)
        nested.addSubview(editor.view)
        content.addSubview(other)
        content.addSubview(nested)
        let window = NSWindow(contentRect: content.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = content
        window.makeFirstResponder(other)
        defer { window.close() }

        XCTAssertTrue(NoteNSTextView.focusEditor(in: window))
        XCTAssertTrue(window.firstResponder === editor.view)
    }

    func testFocusNeedsAnEditor() {
        XCTAssertFalse(NoteNSTextView.focusEditor(in: nil))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        XCTAssertFalse(NoteNSTextView.focusEditor(in: window))
    }
}
