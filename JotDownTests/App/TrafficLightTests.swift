//
//  TrafficLightTests.swift
//  JotDownTests
//

import XCTest
import SwiftUI
@testable import JotDown

@MainActor
final class TrafficLightTests: XCTestCase {
    private func makeController() -> NoteWindowController {
        NoteWindowController(content: NSHostingController(rootView: Color.clear), pin: PinState(), onClose: {})
    }

    /// Distance of the button's centre from the top edge of the window
    private func centerFromTop(_ type: NSWindow.ButtonType, in window: NSWindow) throws -> CGFloat {
        let button = try XCTUnwrap(window.standardWindowButton(type))
        return window.frame.height - button.convert(button.bounds, to: nil).midY
    }

    func testTrafficLightsAreCenteredOnTheTopBar() async throws {
        let controller = makeController()
        controller.showWindow(nil)
        defer { controller.close() }
        let window = try XCTUnwrap(controller.window)
        try await Task.sleep(for: .milliseconds(300))

        for type in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            XCTAssertEqual(try centerFromTop(type, in: window), QuickPadView.windowBarCenter, accuracy: 0.5)
        }
    }

    func testTrafficLightsAreAsFarFromTheLeftEdgeAsFromTheTop() async throws {
        let controller = makeController()
        controller.showWindow(nil)
        defer { controller.close() }
        let window = try XCTUnwrap(controller.window)
        try await Task.sleep(for: .milliseconds(300))

        let button = try XCTUnwrap(window.standardWindowButton(.closeButton))
        let frame = button.convert(button.bounds, to: nil)
        let top = window.frame.height - frame.maxY
        XCTAssertEqual(frame.minX, top, accuracy: 0.5)
    }

    func testTrafficLightsAreMovedBackWhenTheSystemResetsThem() async throws {
        let controller = makeController()
        controller.showWindow(nil)
        defer { controller.close() }
        let window = try XCTUnwrap(controller.window)
        try await Task.sleep(for: .milliseconds(300))

        let button = try XCTUnwrap(window.standardWindowButton(.closeButton))
        button.setFrameOrigin(NSPoint(x: 9, y: 9)) // where AppKit puts it

        // Back in place right away, not on a later pass
        XCTAssertEqual(try centerFromTop(.closeButton, in: window), QuickPadView.windowBarCenter, accuracy: 0.5)
    }

    func testTrafficLightsStayCenteredAfterResizing() async throws {
        let controller = makeController()
        controller.showWindow(nil)
        defer { controller.close() }
        let window = try XCTUnwrap(controller.window)

        window.setContentSize(NSSize(width: window.contentLayoutRect.width + 120, height: window.contentLayoutRect.height + 80))
        try await Task.sleep(for: .milliseconds(300))

        XCTAssertEqual(try centerFromTop(.closeButton, in: window), QuickPadView.windowBarCenter, accuracy: 0.5)
    }
}
