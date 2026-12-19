import XCTest
@testable import JotDown

@MainActor
final class OnboardingStateTests: XCTestCase {
    private var store: TestStore!

    override func setUp() async throws { store = TestStore() }
    override func tearDown() async throws { store.remove() }

    func testNewUserSeesItOnce() {
        let state = OnboardingState(defaults: store.defaults, isTesting: false)
        XCTAssertTrue(state.shouldShow())
        state.isCompleted = true
        XCTAssertFalse(state.shouldShow())
    }

    func testExistingUserIsNotWelcomed() {
        store.settings.fontSize = 18
        let state = OnboardingState(defaults: store.defaults, isTesting: false)
        XCTAssertFalse(state.shouldShow())
        XCTAssertTrue(state.isCompleted)
    }

    func testNeverShownInTests() {
        XCTAssertFalse(OnboardingState(defaults: store.defaults, isTesting: true).shouldShow())
    }
}
