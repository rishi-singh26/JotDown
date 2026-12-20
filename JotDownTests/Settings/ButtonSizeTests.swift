import XCTest
import SwiftUI
@testable import JotDown

/// The yellow buttons keep their height whichever style draws them
@MainActor
final class ButtonSizeTests: XCTestCase {
    func testSendIsAsTallAsTheDestinationPill() {
        for phase in [SendButton.Phase.idle, .sending, .sent] {
            XCTAssertEqual(height(of: SendButton(phase: phase, isEnabled: true, action: {})), SendButton.height, "\(phase)")
        }
        XCTAssertEqual(height(of: SendButton(phase: .idle, isEnabled: false, action: {})), SendButton.height, "dimmed")
    }

    func testGetStartedKeepsItsHeight() {
        XCTAssertEqual(height(of: GetStartedButton(action: {})), GetStartedButton.height)
    }

    func testTheHeightsAreTheOnesTheDesignUsed() {
        XCTAssertEqual(SendButton.height, 32)
        XCTAssertEqual(GetStartedButton.height, 34)
    }

    private func height(of view: some View) -> CGFloat {
        let host = NSHostingView(rootView: view)
        host.layoutSubtreeIfNeeded()
        return host.fittingSize.height
    }
}
