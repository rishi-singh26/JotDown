import XCTest
import SwiftUI
@testable import JotDown

/// A transient popover stops closing by itself once a menu was opened from it, so `PopoverDismisser`
/// closes it when the user moves to another app. The tests use private notification centers: they
/// share nothing with other tests, need no popover and cannot be skipped
@MainActor
final class PopoverDismissTests: XCTestCase {
    private let center = NotificationCenter()
    private let workspaceCenter = NotificationCenter()
    private var closeCount = 0
    private var closed: XCTestExpectation?

    private func makeDismisser(ownProcessID: pid_t = -1) -> PopoverDismisser {
        PopoverDismisser(center: center, workspaceCenter: workspaceCenter, ownProcessID: ownProcessID) { [unowned self] in
            closeCount += 1
            closed?.fulfill()
        }
    }

    private func activation(of app: NSRunningApplication) -> Notification {
        Notification(name: NSWorkspace.didActivateApplicationNotification, object: nil,
                     userInfo: [NSWorkspace.applicationUserInfoKey: app])
    }

    private func expectClose(_ post: () -> Void) async {
        closed = expectation(description: "closes")
        post()
        await fulfillment(of: [closed!], timeout: 2)
    }

    private func expectNoClose(_ post: () -> Void) async {
        closed = expectation(description: "stays open")
        closed?.isInverted = true
        post()
        await fulfillment(of: [closed!], timeout: 0.3)
    }

    func testClosesWhenTheAppResignsActive() async {
        let dismisser = makeDismisser()
        dismisser.start()
        await expectClose { center.post(name: NSApplication.didResignActiveNotification, object: nil) }
        dismisser.stop()
    }

    func testClosesWhenAnotherAppIsActivated() async {
        let dismisser = makeDismisser(ownProcessID: -1)
        dismisser.start()
        // With an own process id of -1 the running test app stands in for "another app"
        await expectClose { workspaceCenter.post(activation(of: .current)) }
        dismisser.stop()
    }

    func testStaysOpenWhenJotDownItselfIsActivated() async {
        let dismisser = makeDismisser(ownProcessID: NSRunningApplication.current.processIdentifier)
        dismisser.start()
        await expectNoClose { workspaceCenter.post(activation(of: .current)) }
        dismisser.stop()
        XCTAssertEqual(closeCount, 0)
    }

    func testDoesNothingBeforeItStartsOrAfterItStops() async {
        let dismisser = makeDismisser()
        await expectNoClose { center.post(name: NSApplication.didResignActiveNotification, object: nil) }
        XCTAssertFalse(dismisser.isActive)

        dismisser.start()
        XCTAssertTrue(dismisser.isActive)
        dismisser.stop()
        XCTAssertFalse(dismisser.isActive)
        await expectNoClose { center.post(name: NSApplication.didResignActiveNotification, object: nil) }
        XCTAssertEqual(closeCount, 0)
    }

    func testStartingTwiceDoesNotCloseTwice() async {
        let dismisser = makeDismisser()
        dismisser.start()
        dismisser.start()
        await expectClose { center.post(name: NSApplication.didResignActiveNotification, object: nil) }
        try? await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(closeCount, 1)
        dismisser.stop()
    }

    func testStopsObservingWhenItIsReleased() async {
        var dismisser: PopoverDismisser? = makeDismisser()
        dismisser?.start()
        dismisser = nil
        await expectNoClose { center.post(name: NSApplication.didResignActiveNotification, object: nil) }
        XCTAssertEqual(closeCount, 0)
    }

    // MARK: - The real popover
    /// The popover of the running app closes when the app resigns. Skipped where it cannot be shown,
    /// such as in a parallel test clone without a menu bar item
    func testTheRealPopoverClosesWhenTheAppResigns() async throws {
        let delegate = try XCTUnwrap(NSApp.delegate as? AppDelegate)
        delegate.popover.close()
        delegate.togglePopover()
        for _ in 0..<30 where !delegate.popover.isShown { try await Task.sleep(for: .milliseconds(100)) }
        try XCTSkipUnless(delegate.popover.isShown, "the popover did not open")
        defer { delegate.popover.close() }

        // The popover starts listening once its animation ends, which can take a while on a busy machine,
        // so the notification is repeated until it has an effect
        for _ in 0..<50 where delegate.popover.isShown {
            NotificationCenter.default.post(name: NSApplication.didResignActiveNotification, object: nil)
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertFalse(delegate.popover.isShown)
    }
}
