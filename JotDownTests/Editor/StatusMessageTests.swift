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

    // MARK: - Spoken
    func testEverydayMessagesAreNotSpoken() {
        XCTAssertNil(StatusMessage.readyToWrite.announcement)
        XCTAssertNil(StatusMessage.typing.announcement)
    }

    func testEveryOtherMessageIsSpokenInFull() {
        let messages: [StatusMessage] = [
            .nothingToSave, .saving(destination: "Notes"), .saved(destination: "Notes › JotDown"),
            .savedWithWarning("Saved, but x"), .saveFailed, .attention("Allow Notes"), .timedOut
        ]
        for message in messages {
            XCTAssertEqual(message.announcement, message.text)
        }
        XCTAssertEqual(StatusMessage.saved(destination: "Notes › JotDown").announcement, "Saved to Notes › JotDown")
    }
}
