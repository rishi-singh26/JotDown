import XCTest
@testable import JotDown

final class ShortcutLookupTests: XCTestCase {
    private let shortcutName = "JotDown Send to Notes"

    func testFindsTheShortcutAmongOthers() {
        let output = "Morning\nJotDown Send to Notes\nGood Evening\n"

        XCTAssertTrue(SystemShortcutLookup.contains(output, name: shortcutName))
    }

    func testDoesNotFindItWhenItIsMissing() {
        XCTAssertFalse(SystemShortcutLookup.contains("Morning\nGood Evening\n", name: shortcutName))
    }

    func testAPartOfAnotherNameIsNotAMatch() {
        XCTAssertFalse(SystemShortcutLookup.contains("JotDown Send to Notes Copy\nMy JotDown Send to Notes\n", name: shortcutName))
        XCTAssertFalse(SystemShortcutLookup.contains("JotDown Send\n", name: shortcutName))
    }

    func testIgnoresSpacesAroundAName() {
        XCTAssertTrue(SystemShortcutLookup.contains("  JotDown Send to Notes  \r\n", name: shortcutName))
    }

    func testAnEmptyListHasNothing() {
        XCTAssertFalse(SystemShortcutLookup.contains("", name: shortcutName))
        XCTAssertFalse(SystemShortcutLookup.contains("\n\n", name: shortcutName))
    }

    func testNamesAreComparedExactly() {
        XCTAssertFalse(SystemShortcutLookup.contains("jotdown send to notes\n", name: shortcutName))
    }

    func testAShortcutNamedWithAccentsIsFound() {
        XCTAssertTrue(SystemShortcutLookup.contains("Café Notizen\n", name: "Café Notizen"))
    }
}
