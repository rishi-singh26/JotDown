import XCTest
import SwiftUI
@testable import JotDown

/// Runs the editor's text view and coordinator without a window
@MainActor
final class NoteTextViewTests: XCTestCase {
    private final class Box { var text: String; var generation = 0; init(_ text: String) { self.text = text } }

    private struct Editor {
        let view: NoteNSTextView
        let coordinator: NoteTextView.Coordinator
        let box: Box
    }

    private func makeEditor(_ text: String) -> Editor {
        let box = Box(text)
        var parent = NoteTextView(text: Binding(get: { box.text }, set: { box.text = $0 }), fontSize: 15, monospaced: false)
        parent.draftGeneration = { box.generation }
        let coordinator = parent.makeCoordinator()
        let view = NoteNSTextView(frame: NSRect(x: 0, y: 0, width: 300, height: 200))
        view.isRichText = false
        view.allowsUndo = true
        view.delegate = coordinator
        coordinator.load(view)
        coordinator.undoManager.disableUndoRegistration()
        // Tests have no events to group undo steps by, so `event` does it
        coordinator.undoManager.groupsByEvent = false
        return Editor(view: view, coordinator: coordinator, box: box)
    }

    /// Every character has the look a full restyle would give it
    private func assertFullyStyled(_ view: NSTextView, file: StaticString = #filePath, line: UInt = #line) {
        guard let storage = view.textStorage else { return XCTFail("No text storage", file: file, line: line) }
        let layout = NoteTextStyler.titleLayout(in: view.string as NSString)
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

    func testEditsInALongBodyLineStayStyled() {
        let editor = makeEditor("Title\n" + String(repeating: "word ", count: 200))
        editor.view.insertText("😀", replacementRange: NSRange(location: 500, length: 0))
        editor.view.insertText("pasted\nlines", replacementRange: NSRange(location: 300, length: 4))
        assertFullyStyled(editor.view)
    }

    // MARK: - Changes made in the other editor
    /// One step of the undo history, as one event is in the app
    private func event(_ editor: Editor, _ action: () -> Void) {
        editor.coordinator.undoManager.beginUndoGrouping()
        action()
        editor.coordinator.undoManager.endUndoGrouping()
    }

    private func type(_ text: String, in editor: Editor) {
        event(editor) { editor.view.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0)) }
    }

    private func makeUndoableEditor(_ text: String) -> Editor {
        let editor = makeEditor(text)
        editor.coordinator.undoManager.enableUndoRegistration()
        return editor
    }

    private func changeElsewhere(_ editor: Editor, to text: String) {
        editor.box.text = text
        editor.coordinator.update(editor.view, evenIfHidden: true)
    }

    func testAChangeElsewhereIsUndoneFirstAndKeepsTheHistory() {
        let editor = makeUndoableEditor("Title\n")
        XCTAssertTrue(editor.view.undoManager === editor.coordinator.undoManager)
        type("mine", in: editor)
        changeElsewhere(editor, to: "Title\nmine, theirs")
        XCTAssertEqual(editor.view.string, "Title\nmine, theirs")
        assertFullyStyled(editor.view)

        editor.coordinator.undoManager.undo()
        XCTAssertEqual(editor.view.string, "Title\nmine")
        XCTAssertEqual(editor.box.text, "Title\nmine")

        editor.coordinator.undoManager.undo()
        XCTAssertEqual(editor.view.string, "Title\n")
        XCTAssertEqual(editor.box.text, "Title\n")
        assertFullyStyled(editor.view)

        editor.coordinator.undoManager.redo()
        XCTAssertEqual(editor.box.text, "Title\nmine")
    }

    func testAChangeElsewhereIsAStepOfItsOwn() {
        let editor = makeUndoableEditor("start")
        editor.coordinator.undoManager.groupsByEvent = true
        editor.box.text = "start, theirs"
        editor.coordinator.update(editor.view, evenIfHidden: true)

        // Nothing is left open for the next typing to join
        XCTAssertEqual(editor.coordinator.undoManager.groupingLevel, 0)
        XCTAssertTrue(editor.coordinator.undoManager.groupsByEvent)
    }

    func testARunOfChangesElsewhereIsOneStep() {
        let editor = makeUndoableEditor("Title\n")
        type("mine ", in: editor)
        for end in 1...11 {
            changeElsewhere(editor, to: "Title\nmine " + "hello world".prefix(end))
        }

        editor.coordinator.undoManager.undo()
        XCTAssertEqual(editor.box.text, "Title\nmine ")
        editor.coordinator.undoManager.redo()
        XCTAssertEqual(editor.box.text, "Title\nmine hello world")
        assertFullyStyled(editor.view)
        editor.coordinator.undoManager.undo()
        editor.coordinator.undoManager.undo()
        XCTAssertEqual(editor.box.text, "Title\n")
    }

    func testTypingHereEndsTheRun() {
        let editor = makeUndoableEditor("a")
        changeElsewhere(editor, to: "a b")
        type(" c", in: editor)
        changeElsewhere(editor, to: "a b c d")

        for expected in ["a b c", "a b", "a"] {
            editor.coordinator.undoManager.undo()
            XCTAssertEqual(editor.box.text, expected)
        }
    }

    func testChangesWhichCancelOutLeaveNothingToUndo() {
        let editor = makeUndoableEditor("a")
        changeElsewhere(editor, to: "ab")
        changeElsewhere(editor, to: "a")
        XCTAssertFalse(editor.coordinator.undoManager.canUndo)
    }

    func testTheCaretKeepsItsPlaceBetweenTwoChanges() {
        let editor = makeEditor("Title\nfirst line\nlast line")
        editor.view.setSelectedRange(NSRange(location: 11, length: 0)) // after "first"
        changeElsewhere(editor, to: "A Title\nfirst line\nlast line!")
        XCTAssertEqual(editor.view.selectedRange(), NSRange(location: 13, length: 0))
    }

    // MARK: - The draft changing during composition
    private func compose(_ text: String, in editor: Editor) {
        editor.view.setMarkedText(text, selectedRange: NSRange(location: (text as NSString).length, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0))
    }

    func testComposingThroughASendDoesNotBringTheNoteBack() {
        let editor = makeEditor("sent ")
        compose("にほん", in: editor)
        editor.box.text = ""
        editor.box.generation += 1
        editor.coordinator.update(editor.view)

        editor.view.commitComposition()

        XCTAssertEqual(editor.box.text, "にほん")
        XCTAssertEqual(editor.view.string, "にほん")
        assertFullyStyled(editor.view)
    }

    func testComposingKeepsWhatWasTypedElsewhereMeanwhile() {
        let editor = makeEditor("Hi ")
        compose("にほん", in: editor)
        editor.box.text = "Oh, Hi "
        editor.coordinator.update(editor.view, evenIfHidden: true)

        editor.view.commitComposition()

        XCTAssertEqual(editor.box.text, "Oh, Hi にほん")
        XCTAssertEqual(editor.view.string, "Oh, Hi にほん")
    }

    func testComposingStaysInPlaceBetweenTwoChanges() {
        let editor = makeEditor("Title\nfirst line\nlast line")
        editor.view.setSelectedRange(NSRange(location: 11, length: 0))
        compose("にほん", in: editor)
        editor.box.text = "A Title\nfirst line\nlast line!"

        editor.view.commitComposition()

        XCTAssertEqual(editor.box.text, "A Title\nfirstにほん line\nlast line!")
    }

    func testTheCaretStaysWithItsTextThroughAChangeElsewhere() {
        let editor = makeUndoableEditor("Title\nBody")
        editor.view.setSelectedRange(NSRange(location: 8, length: 0))
        changeElsewhere(editor, to: "A Title\nBody")
        XCTAssertEqual(editor.view.selectedRange().location, 10)
        changeElsewhere(editor, to: "A Title\nBody and more")
        XCTAssertEqual(editor.view.selectedRange().location, 10)
        assertFullyStyled(editor.view)
    }

    func testAHiddenEditorWaitsUntilItIsShown() {
        let editor = makeEditor("Old")
        editor.box.text = "New"
        editor.coordinator.update(editor.view)
        XCTAssertEqual(editor.view.string, "Old")

        editor.coordinator.update(editor.view, evenIfHidden: true)
        XCTAssertEqual(editor.view.string, "New")
    }

    func testSendingOrClearingEndsTheHistory() {
        let editor = makeUndoableEditor("")
        type("sent", in: editor)
        XCTAssertTrue(editor.coordinator.undoManager.canUndo)

        editor.box.text = ""
        editor.box.generation += 1
        // Even while hidden
        editor.coordinator.update(editor.view)

        XCTAssertEqual(editor.view.string, "")
        XCTAssertFalse(editor.coordinator.undoManager.canUndo)
    }

    func testAChangeNeverCutsACharacterInTwo() throws {
        // The two emoji share their first UTF-16 unit, and the accented letters their base
        for (old, new) in [("a😀b", "a😁b"), ("e\u{301}x", "e\u{300}x"), ("👨‍👩‍👧", "👨‍👩‍👦"), ("ab", "ab\u{301}")] {
            let a = old as NSString, b = new as NSString
            let change = try XCTUnwrap(TextChange(from: a, to: b))
            XCTAssertEqual(a.rangeOfComposedCharacterSequences(for: change.oldRange), change.oldRange, old)
            XCTAssertEqual(b.rangeOfComposedCharacterSequences(for: change.newRange), change.newRange, new)
            XCTAssertEqual(a.replacingCharacters(in: change.oldRange, with: b.substring(with: change.newRange)), new)
        }
        XCTAssertNil(TextChange(from: "same", to: "same"))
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

        var shown = 0
        editor.view.onShow = { shown += 1 }

        XCTAssertTrue(NoteNSTextView.focusEditor(in: window))
        XCTAssertTrue(window.firstResponder === editor.view)
        XCTAssertGreaterThanOrEqual(shown, 1, "Focusing brings the editor up to date")
    }

    func testFocusNeedsAnEditor() {
        XCTAssertFalse(NoteNSTextView.focusEditor(in: nil))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        XCTAssertFalse(NoteNSTextView.focusEditor(in: window))
    }
}
