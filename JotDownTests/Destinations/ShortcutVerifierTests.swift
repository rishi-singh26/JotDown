import XCTest
@testable import JotDown

@MainActor
final class ShortcutVerifierTests: XCTestCase {
    private var store: TestStore!
    private var runner: FakeScriptRunner!
    private var verifier: ShortcutVerifier!

    override func setUp() async throws {
        store = TestStore()
        runner = FakeScriptRunner()
        verifier = ShortcutVerifier(destination: AppleNotesDestination(settings: store.notesSettings, runner: runner))
    }

    override func tearDown() async throws {
        store.remove()
    }

    func testSuccess() async {
        await verifier.verify()

        XCTAssertTrue(store.notesSettings.isShortcutVerified)
        XCTAssertFalse(verifier.showError)
        XCTAssertFalse(verifier.isVerifying)
        XCTAssertEqual(runner.calls.first?.input, ShortcutVerifier.testNote)
    }

    func testFailure() async {
        store.notesSettings.isShortcutVerified = true
        runner.handler = { _ in throw ScriptError.failed("missing") }

        await verifier.verify()

        XCTAssertFalse(store.notesSettings.isShortcutVerified)
        XCTAssertTrue(verifier.showError)
        XCTAssertFalse(verifier.isVerifying)
    }

    func testCannotVerifyTwiceAtOnce() async {
        runner.handler = { [verifier] _ in
            let verifying = await verifier!.isVerifying
            XCTAssertTrue(verifying)
            await verifier!.verify()
        }

        await verifier.verify()

        XCTAssertEqual(runner.calls.count, 1)
    }
}
