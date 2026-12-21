import XCTest
@testable import JotDown

final class NoteTextStylerTests: XCTestCase {
    func testEmptyTextHasAnEmptyTitle() {
        let layout = NoteTextStyler.titleLayout(in: "")
        XCTAssertEqual(layout.paragraph, NSRange(location: 0, length: 0))
        XCTAssertTrue(NoteTextStyler.isTitle(caret: 0, in: layout))
    }

    func testSingleLineIsAllTitle() {
        let layout = NoteTextStyler.titleLayout(in: "Offsite")
        XCTAssertEqual(layout.paragraph, NSRange(location: 0, length: 7))
        XCTAssertEqual(layout.contentsEnd, 7)
    }

    func testTitleEndsAtTheFirstLineBreak() {
        let layout = NoteTextStyler.titleLayout(in: "Title\nBody")
        XCTAssertEqual(layout.paragraph, NSRange(location: 0, length: 6))
        XCTAssertEqual(layout.contentsEnd, 5)
        XCTAssertTrue(NoteTextStyler.isTitle(caret: 5, in: layout))
        XCTAssertFalse(NoteTextStyler.isTitle(caret: 6, in: layout))
    }

    func testWindowsAndUnicodeLineBreaks() {
        XCTAssertEqual(NoteTextStyler.titleLayout(in: "A\r\nB").paragraph, NSRange(location: 0, length: 3))
        // A line separator stays inside the paragraph, as in the text view
        XCTAssertEqual(NoteTextStyler.titleLayout(in: "A\u{2028}B").contentsEnd, 3)
        XCTAssertEqual(NoteTextStyler.titleLayout(in: "A\u{2029}B").contentsEnd, 1)
    }

    func testEmptyFirstLine() {
        let layout = NoteTextStyler.titleLayout(in: "\nBody")
        XCTAssertEqual(layout.contentsEnd, 0)
        XCTAssertEqual(layout.paragraph, NSRange(location: 0, length: 1))
    }

    func testEmojiAndRightToLeftTitles() {
        XCTAssertEqual(NoteTextStyler.titleLayout(in: "😀 hi\nx").contentsEnd, ("😀 hi" as NSString).length)
        XCTAssertEqual(NoteTextStyler.titleLayout(in: "مرحبا\nx").contentsEnd, 5)
    }

    func testTitleIsLargerAndHeavier() {
        let body = NoteTextStyler.bodyAttributes(size: 15, monospaced: false)[.font] as? NSFont
        let title = NoteTextStyler.titleAttributes(size: 15, monospaced: false)[.font] as? NSFont
        XCTAssertEqual(body?.pointSize, 15)
        XCTAssertEqual(title?.pointSize, 18)
        let mono = NoteTextStyler.titleAttributes(size: 15, monospaced: true)[.font] as? NSFont
        XCTAssertTrue(mono?.isFixedPitch ?? false)
    }
}

final class NoteTextStylerDirtyRangeTests: XCTestCase {
    private func dirty(_ edit: NSRange, in text: String) -> String {
        let range = NoteTextStyler.dirtyRange(edit: edit, in: text as NSString)
        return (text as NSString).substring(with: range)
    }

    func testEditInTheBodyOnlyDirtiesTheNewText() {
        XCTAssertEqual(dirty(NSRange(location: 8, length: 1), in: "Title\nBody one\nBody two"), "d")
    }

    func testEditCuttingAnEmojiTakesAllOfIt() {
        XCTAssertEqual(dirty(NSRange(location: 3, length: 1), in: "T\n😀"), "😀")
    }

    func testEditInTheTitleAlsoDirtiesTheNextParagraph() {
        XCTAssertEqual(dirty(NSRange(location: 2, length: 1), in: "Title\nBody one\nBody two"), "Title\nBody one\n")
    }

    func testEditSpanningParagraphsCoversThemAll() {
        XCTAssertEqual(dirty(NSRange(location: 8, length: 10), in: "Title\nBody one\nBody two\nLast"), "dy one\nBod")
    }

    func testEditAtTheEndOfASingleLineTitleDirtiesIt() {
        XCTAssertEqual(dirty(NSRange(location: 3, length: 0), in: "One"), "One")
    }

    func testOutOfRangeEditsAreClamped() {
        XCTAssertEqual(dirty(NSRange(location: 500, length: 5), in: "One"), "One")
        XCTAssertEqual(NoteTextStyler.dirtyRange(edit: NSRange(location: 0, length: 0), in: ""), NSRange(location: 0, length: 0))
    }
}
