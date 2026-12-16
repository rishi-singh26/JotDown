import XCTest
@testable import JotDown

/// Guards the fix for windows opening behind other apps when reopened with a hotkey.
///
/// Real focus depends on macOS and the other running apps, so these tests check what the app
/// does to get it: ask to be activated twice, the second time on the next run loop turn,
/// and put the window in front.
@MainActor
final class WindowFocusTests: XCTestCase {
    private struct Activation {
        let policy: NSApplication.ActivationPolicy
    }

    private var delegate: AppDelegate!
    private var originalActivate: (@MainActor () -> Void)!
    private var activations: [Activation] = []

    override func setUp() async throws {
        delegate = try XCTUnwrap(NSApp.delegate as? AppDelegate)
        closeWindows()
        await nextRunLoopTurn()

        activations = []
        originalActivate = delegate.activateApp
        delegate.activateApp = { [unowned self] in
            activations.append(Activation(policy: NSApp.activationPolicy()))
            originalActivate()
        }
    }

    override func tearDown() async throws {
        closeWindows()
        await nextRunLoopTurn()
        delegate.activateApp = originalActivate
        UserDefaults.standard.removeObject(forKey: "NSWindow Frame \(AppEnvironment.windowAutosaveName)")
    }

    private func closeWindows() {
        delegate.jotDownWindowController?.window?.close()
        delegate.settingsWindowController?.window?.close()
    }

    /// Returns after the work already queued on the main queue has run
    private func nextRunLoopTurn() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }
    }

    /// Opens a window and checks both activation requests
    private func assertTakesFocus(
        _ open: () -> Void,
        window: () -> NSWindow?,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        activations = []
        open()
        XCTAssertEqual(activations.count, 1, "Immediate activation", file: file, line: line)

        await nextRunLoopTurn()

        XCTAssertEqual(activations.count, 2, "Delayed activation", file: file, line: line)
        // A menu-bar-only app cannot take focus for a normal window, so it must join the Dock first
        XCTAssertTrue(activations.allSatisfy { $0.policy == .regular }, file: file, line: line)

        let opened = try XCTUnwrap(window(), file: file, line: line)
        XCTAssertTrue(opened.isVisible, file: file, line: line)
        XCTAssertTrue(opened.canBecomeKey, file: file, line: line)
        XCTAssertIdentical(NSApp.orderedWindows.first { $0.isVisible && $0.canBecomeKey }, opened, file: file, line: line)
    }

    private func assertJotDownWindowTakesFocus(file: StaticString = #filePath, line: UInt = #line) async throws {
        try await assertTakesFocus(
            delegate.openJotDownWindow,
            window: { delegate.jotDownWindowController?.window },
            file: file,
            line: line
        )
    }

    private func assertSettingsWindowTakesFocus(file: StaticString = #filePath, line: UInt = #line) async throws {
        try await assertTakesFocus(
            delegate.openSettingsWindow,
            window: { delegate.settingsWindowController?.window },
            file: file,
            line: line
        )
    }

    func testEveryReopenOfTheJotDownWindowTakesFocus() async throws {
        for _ in 1...3 {
            try await assertJotDownWindowTakesFocus()

            delegate.jotDownWindowController?.window?.performClose(nil) // same as ⌘W
            await nextRunLoopTurn()

            XCTAssertNil(delegate.jotDownWindowController)
            XCTAssertEqual(NSApp.activationPolicy(), .accessory)
        }
    }

    /// Hiding the app on close made the next window flash to the front and drop behind again
    func testClosingTheLastWindowDoesNotHideTheApp() async throws {
        try await assertJotDownWindowTakesFocus()

        delegate.jotDownWindowController?.window?.close()
        await nextRunLoopTurn()

        XCTAssertFalse(NSApp.isHidden)
    }

    func testAnOpenWindowComesBackToTheFront() async throws {
        try await assertJotDownWindowTakesFocus()
        try await assertSettingsWindowTakesFocus() // now covers the JotDown window

        try await assertJotDownWindowTakesFocus()
    }

    func testReopeningSettingsTakesFocus() async throws {
        try await assertSettingsWindowTakesFocus()
        delegate.settingsWindowController?.window?.performClose(nil)
        await nextRunLoopTurn()

        try await assertSettingsWindowTakesFocus()
    }

    func testAWindowClosedStraightAwayStaysClosed() async {
        delegate.openJotDownWindow()
        let window = delegate.jotDownWindowController?.window
        window?.close()

        await nextRunLoopTurn()

        XCTAssertEqual(activations.count, 1)
        XCTAssertEqual(window?.isVisible, false)
        XCTAssertNil(delegate.jotDownWindowController)
    }
}
