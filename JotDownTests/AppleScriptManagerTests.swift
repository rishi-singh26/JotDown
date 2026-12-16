import XCTest
@testable import JotDown

final class AppleScriptManagerTests: XCTestCase {
    private var runner: FakeScriptRunner!
    private var manager: AppleScriptManager!

    override func setUp() {
        runner = FakeScriptRunner()
        manager = AppleScriptManager(runner: runner)
    }

    // MARK: - HTML
    func testHTMLEscapesSpecialCharacters() {
        XCTAssertEqual(
            AppleScriptManager.convertToNotesHTML("a < b && <div> \"q\" \\", useMonoSpaced: false),
            "<p>a &lt; b &amp;&amp; &lt;div&gt; \"q\" \\</p>"
        )
    }

    func testHTMLKeepsLinesAndTabs() {
        XCTAssertEqual(
            AppleScriptManager.convertToNotesHTML("one\n\n\ttwo", useMonoSpaced: false),
            "<p>one</p><p></p><p>&nbsp;&nbsp;&nbsp;&nbsp;two</p>"
        )
    }

    func testHTMLMonospaced() {
        XCTAssertEqual(
            AppleScriptManager.convertToNotesHTML("a\nb", useMonoSpaced: true),
            "<p><code>a</code></p><p><code>b</code></p>"
        )
    }

    // MARK: - Saving
    func testSaveWithAppleScriptPassesNoteAsInput() async throws {
        let note = "\" & (do shell script \"echo pwned\") & \""
        let result = try await manager.saveNote(content: note, withShortcut: false, useMonoSpaced: false)

        XCTAssertEqual(result, .saved)
        XCTAssertEqual(runner.calls.count, 1)
        XCTAssertEqual(runner.calls[0].script, AppleScriptManager.notesScript)
        XCTAssertEqual(runner.calls[0].arguments, [AppConstants.appName])
        XCTAssertEqual(runner.calls[0].input, "<div><p>\" &amp; (do shell script \"echo pwned\") &amp; \"</p></div>")
    }

    func testSaveWithShortcutPassesRawNote() async throws {
        let result = try await manager.saveNote(content: "<b>\n\"x\"", withShortcut: true, useMonoSpaced: true)

        XCTAssertEqual(result, .saved)
        XCTAssertEqual(runner.calls.count, 1)
        XCTAssertEqual(runner.calls[0].script, AppleScriptManager.shortcutScript)
        XCTAssertEqual(runner.calls[0].arguments, [AppConstants.shortcutName])
        XCTAssertEqual(runner.calls[0].input, "<b>\n\"x\"")
    }

    func testFailedShortcutFallsBackToAppleScript() async throws {
        runner.handler = { call in
            if call.script == AppleScriptManager.shortcutScript { throw ScriptError.failed("missing") }
        }

        let result = try await manager.saveNote(content: "note", withShortcut: true, useMonoSpaced: false)

        XCTAssertEqual(result, .savedAfterShortcutFailed)
        XCTAssertEqual(runner.calls.map(\.script), [AppleScriptManager.shortcutScript, AppleScriptManager.notesScript])
    }

    func testThrowsWhenBothWaysFail() async {
        runner.handler = { _ in throw ScriptError.permissionDenied }

        do {
            _ = try await manager.saveNote(content: "note", withShortcut: true, useMonoSpaced: false)
            XCTFail("Expected an error")
        } catch {
            XCTAssertEqual(error as? ScriptError, .permissionDenied)
        }
        XCTAssertEqual(runner.calls.count, 2)
    }

    // MARK: - Errors
    func testErrorFromStandardError() {
        XCTAssertEqual(
            ScriptError(standardError: "execution error: Not authorized to send Apple events to Notes. (-1743)\n"),
            .permissionDenied
        )
        XCTAssertEqual(ScriptError(standardError: " boom (-2700)\n"), .failed("boom (-2700)"))
    }

    func testScriptsDoNotSwallowErrors() {
        for script in [AppleScriptManager.notesScript, AppleScriptManager.shortcutScript] {
            XCTAssertFalse(script.contains("on error"))
            XCTAssertFalse(script.contains("display dialog"))
        }
    }
}
