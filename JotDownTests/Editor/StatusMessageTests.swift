import XCTest
@testable import JotDown

final class StatusMessageTests: XCTestCase {
    func testAttentionShowsItsOwnText() {
        XCTAssertEqual(StatusMessage.attention("Allow Notes in Settings").text, "Allow Notes in Settings")
    }

    func testAttentionIsDifferentFromAFailure() {
        XCTAssertNotEqual(StatusMessage.attention("x").color, StatusMessage.saveFailed.color)
        XCTAssertEqual(StatusMessage.attention("x").color, StatusMessage.nothingToSave.color)
    }

    func testMessagesAreComparedByTheirText() {
        XCTAssertEqual(StatusMessage.attention("a"), .attention("a"))
        XCTAssertNotEqual(StatusMessage.attention("a"), .attention("b"))
    }
}
