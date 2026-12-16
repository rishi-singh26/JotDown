import XCTest
@testable import JotDown

/// Runs the real `osascript` with harmless scripts which need no permission
final class ScriptRunnerTests: XCTestCase {
    private let runner = OSAScriptRunner()
    private let echo = OSAScriptRunner.readInputHandler + """
    on run argv
        return readInput()
    end run
    """

    func testInputArrivesByteForByte() async throws {
        let values = [
            "plain",
            "",
            "-leading dash",
            "\"quotes\" and a trailing \\",
            "line1\nline2\r\nline3\ttab",
            "caf\u{E9} \u{D55C}\u{AE00} 😀",
            "\" & (do shell script \"echo pwned\") & \"",
            String(repeating: "long line é\n", count: 50_000),
        ]

        for value in values {
            let output = try await runner.run(echo, arguments: [], input: value)
            XCTAssertEqual(Array(output.utf8), Array(value.utf8), "Changed: \(value.prefix(40))")
        }
    }

    func testArguments() async throws {
        let output = try await runner.run("on run argv\nreturn item 1 of argv\nend run", arguments: [AppleNotesDestination.shortcutName], input: "")
        XCTAssertEqual(output, AppleNotesDestination.shortcutName)
    }

    func testScriptErrorThrows() async {
        do {
            try await runner.run("error \"boom\"", arguments: [], input: "")
            XCTFail("Expected an error")
        } catch ScriptError.failed(let message) {
            XCTAssertTrue(message.contains("boom"))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testPermissionErrorThrows() async {
        do {
            try await runner.run("error \"no\" number -1743", arguments: [], input: "")
            XCTFail("Expected an error")
        } catch {
            XCTAssertEqual(error as? ScriptError, .permissionDenied)
        }
    }

    func testUnreadInputDoesNotKillTheApp() async throws {
        let output = try await runner.run("return \"done\"", arguments: [], input: String(repeating: "x", count: 1_000_000))
        XCTAssertEqual(output, "done")
    }

    func testSlowScriptTimesOut() async {
        let runner = OSAScriptRunner(timeout: 1)
        let start = Date()

        do {
            try await runner.run("delay 30", arguments: [], input: "")
            XCTFail("Expected a timeout")
        } catch {
            XCTAssertEqual(error as? ScriptError, .timedOut)
        }
        XCTAssertLessThan(Date().timeIntervalSince(start), 10)
    }

    func testProductionScriptsCompile() throws {
        let output = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).scpt")
        defer { try? FileManager.default.removeItem(at: output) }

        for source in [AppleNotesDestination.notesScript, AppleNotesDestination.shortcutScript] {
            let compiler = Process()
            compiler.executableURL = URL(fileURLWithPath: "/usr/bin/osacompile")
            compiler.arguments = ["-o", output.path, "-e", source]
            try compiler.run()
            compiler.waitUntilExit()
            XCTAssertEqual(compiler.terminationStatus, 0, source)
        }
    }
}
