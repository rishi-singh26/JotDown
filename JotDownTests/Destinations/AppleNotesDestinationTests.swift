import XCTest
@testable import JotDown

@MainActor
final class AppleNotesDestinationTests: XCTestCase {
    private var store: TestStore!
    private var runner: FakeScriptRunner!
    private var destination: AppleNotesDestination!

    override func setUp() async throws {
        store = TestStore()
        runner = FakeScriptRunner()
        destination = AppleNotesDestination(settings: store.notesSettings, runner: runner)
    }

    override func tearDown() async throws {
        store.remove()
    }

    private func useShortcut() {
        store.notesSettings.isShortcutVerified = true
        store.notesSettings.useShortcutToSave = true
    }

    private func error(saving text: String) async -> DestinationError? {
        do {
            _ = try await destination.save(Note(text: text, monospaced: false))
            XCTFail("Expected an error")
            return nil
        } catch {
            return error as? DestinationError
        }
    }

    // MARK: - HTML
    func testHTMLEscapesSpecialCharacters() {
        XCTAssertEqual(
            AppleNotesHTML.convert("a < b && <div> \"q\" \\", useMonoSpaced: false),
            "<p>a &lt; b &amp;&amp; &lt;div&gt; \"q\" \\</p>"
        )
    }

    func testHTMLKeepsLinesAndTabs() {
        XCTAssertEqual(
            AppleNotesHTML.convert("one\n\n\ttwo", useMonoSpaced: false),
            "<p>one</p><p></p><p>&nbsp;&nbsp;&nbsp;&nbsp;two</p>"
        )
    }

    func testHTMLMonospaced() {
        XCTAssertEqual(
            AppleNotesHTML.convert("a\nb", useMonoSpaced: true),
            "<p><code>a</code></p><p><code>b</code></p>"
        )
    }

    // MARK: - Saving
    func testSaveWithAppleScriptPassesNoteAsInput() async throws {
        let note = "\" & (do shell script \"echo pwned\") & \""
        let receipt = try await destination.save(Note(text: note, monospaced: false))

        XCTAssertNil(receipt.warning)
        XCTAssertEqual(runner.calls.count, 1)
        XCTAssertEqual(runner.calls[0].script, AppleNotesDestination.notesScript)
        XCTAssertEqual(runner.calls[0].arguments, [AppConstants.appName])
        XCTAssertEqual(runner.calls[0].input, "<div><p>\" &amp; (do shell script \"echo pwned\") &amp; \"</p></div>")
    }

    func testSaveWithShortcutPassesRawNote() async throws {
        useShortcut()
        let receipt = try await destination.save(Note(text: "<b>\n\"x\"", monospaced: true))

        XCTAssertNil(receipt.warning)
        XCTAssertEqual(runner.calls.count, 1)
        XCTAssertEqual(runner.calls[0].script, AppleNotesDestination.shortcutScript)
        XCTAssertEqual(runner.calls[0].arguments, [AppleNotesDestination.shortcutName])
        XCTAssertEqual(runner.calls[0].input, "<b>\n\"x\"")
    }

    func testFailedShortcutFallsBackToAppleScript() async throws {
        useShortcut()
        runner.handler = { call in
            if call.script == AppleNotesDestination.shortcutScript { throw ScriptError.failed("missing") }
        }

        let receipt = try await destination.save(Note(text: "note", monospaced: false))

        XCTAssertEqual(receipt.warning, "Saved directly. The Shortcut didn't respond")
        XCTAssertEqual(runner.calls.map(\.script), [AppleNotesDestination.shortcutScript, AppleNotesDestination.notesScript])
        XCTAssertFalse(store.notesSettings.isShortcutVerified)
        XCTAssertFalse(store.notesSettings.useShortcutToSave)
    }

    func testTimedOutShortcutDoesNotFallBack() async {
        useShortcut()
        runner.handler = { _ in throw ScriptError.timedOut }

        let error = await error(saving: "note")

        XCTAssertEqual(error, .timedOut)
        XCTAssertEqual(runner.calls.count, 1)
        XCTAssertTrue(store.notesSettings.useShortcutToSave)
    }

    func testShortcutWithoutPermissionDoesNotFallBack() async {
        useShortcut()
        runner.handler = { _ in throw ScriptError.permissionDenied }

        let error = await error(saving: "note")

        XCTAssertEqual(error, .actionRequired(AppleNotesDestination.permissionRecovery(for: .shortcutsEvents)))
        XCTAssertEqual(runner.calls.count, 1, "Saving another way would hide that permission is missing")
        XCTAssertEqual(runner.calls[0].script, AppleNotesDestination.shortcutScript)
        XCTAssertTrue(store.notesSettings.isShortcutVerified)
        XCTAssertTrue(store.notesSettings.useShortcutToSave)
    }

    func testThrowsWhenTheShortcutFailsAndSoDoesAppleScript() async {
        useShortcut()
        runner.handler = { call in
            throw call.script == AppleNotesDestination.shortcutScript ? ScriptError.failed("gone") : ScriptError.permissionDenied
        }

        let error = await error(saving: "note")

        XCTAssertEqual(error, .actionRequired(AppleNotesDestination.permissionRecovery(for: .notes)))
        XCTAssertEqual(runner.calls.count, 2)
    }

    func testScriptFailureKeepsItsMessage() async {
        runner.handler = { _ in throw ScriptError.failed("no account") }

        let error = await error(saving: "note")

        XCTAssertEqual(error, .failed("no account"))
    }

    // MARK: - Errors
    func testErrorFromStandardError() {
        XCTAssertEqual(
            ScriptError(standardError: "execution error: Not authorized to send Apple events to Notes. (-1743)\n"),
            .permissionDenied
        )
        XCTAssertEqual(
            ScriptError(standardError: "39:98: execution error: Not authorised to send Apple events to Shortcuts Events. (-1743)\n"),
            .permissionDenied
        )
        XCTAssertEqual(
            ScriptError(standardError: "execution error: Shortcuts Events got an error: Can\u{2019}t get shortcut \"JotDown Send to Notes\". (-1728)\n"),
            .shortcutNotFound
        )
        // The same code from another script is an ordinary failure
        XCTAssertEqual(
            ScriptError(standardError: "execution error: Notes got an error: Can\u{2019}t get account \"iCloud\". (-1728)\n"),
            .failed("execution error: Notes got an error: Can\u{2019}t get account \"iCloud\". (-1728)")
        )
        XCTAssertEqual(ScriptError(standardError: " boom (-2700)\n"), .failed("boom (-2700)"))
    }

    func testScriptsDoNotSwallowErrors() {
        for script in [AppleNotesDestination.notesScript, AppleNotesDestination.shortcutScript] {
            XCTAssertFalse(script.contains("on error"))
            XCTAssertFalse(script.contains("display dialog"))
        }
    }
}
