import XCTest
import SwiftUI
@testable import JotDown

@MainActor
final class EditorPaneTests: XCTestCase {
    private var store: TestStore!
    private var container: AppContainer!

    override func setUp() async throws {
        store = TestStore()
        container = AppContainer(defaults: store.defaults, runner: FakeScriptRunner())
    }

    override func tearDown() async throws {
        store.remove()
    }

    // MARK: - The sizes
    func testTheSizesRunFromTenToThirtyPointsInSingleSteps() {
        XCTAssertEqual(EditorPane.fontRange, 10.0...30.0)
        XCTAssertEqual(EditorPane.fontStep, 1)
    }

    func testTheDefaultSizeIsOneOfTheChoices() {
        let size = container.settings.fontSize
        XCTAssertTrue(EditorPane.fontRange.contains(size))
        XCTAssertEqual(size.truncatingRemainder(dividingBy: EditorPane.fontStep), 0, "A step lands on whole sizes")
    }

    // MARK: - The stepper
    func testTheTextSizeRowHasOneStepper() throws {
        let (window, steppers) = try renderedSteppers()
        defer { window.close() }

        XCTAssertEqual(steppers.count, 1, "The text size row needs its stepper")
    }

    func testTheStepperRaisesTheSizeByOnePoint() async throws {
        container.settings.fontSize = 15
        let (window, steppers) = try renderedSteppers()
        defer { window.close() }

        press(try XCTUnwrap(steppers.first), by: 1)
        try await settle()

        XCTAssertEqual(container.settings.fontSize, 16)
    }

    func testTheStepperLowersTheSizeByOnePoint() async throws {
        container.settings.fontSize = 15
        let (window, steppers) = try renderedSteppers()
        defer { window.close() }

        press(try XCTUnwrap(steppers.first), by: -1)
        try await settle()

        XCTAssertEqual(container.settings.fontSize, 14)
    }

    func testTheStepperStopsAtTheLargestSize() async throws {
        container.settings.fontSize = EditorPane.fontRange.upperBound
        let (window, steppers) = try renderedSteppers()
        defer { window.close() }

        press(try XCTUnwrap(steppers.first), by: 1)
        try await settle()

        XCTAssertEqual(container.settings.fontSize, EditorPane.fontRange.upperBound)
    }

    func testTheStepperStopsAtTheSmallestSize() async throws {
        container.settings.fontSize = EditorPane.fontRange.lowerBound
        let (window, steppers) = try renderedSteppers()
        defer { window.close() }

        press(try XCTUnwrap(steppers.first), by: -1)
        try await settle()

        XCTAssertEqual(container.settings.fontSize, EditorPane.fontRange.lowerBound)
    }

    /// Does what a click on one of the stepper's arrows does: moves its value and sends its action
    private func press(_ stepper: NSStepper, by direction: Double) {
        stepper.doubleValue += direction * stepper.increment
        stepper.sendAction(stepper.action, to: stepper.target)
    }

    private func settle() async throws {
        try await Task.sleep(for: .milliseconds(200))
    }

    /// Renders the pane and returns the steppers found in it
    private func renderedSteppers() throws -> (NSWindow, [NSStepper]) {
        let pane = EditorPane(settings: container.settings)
        let window = NSWindow(contentViewController: NSHostingController(rootView: pane.frame(width: 600, height: 700)))
        window.isReleasedWhenClosed = false
        window.orderFront(nil)
        window.layoutIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        return (window, Self.steppers(in: try XCTUnwrap(window.contentView)))
    }

    private static func steppers(in view: NSView) -> [NSStepper] {
        (view as? NSStepper).map { [$0] } ?? view.subviews.flatMap(steppers(in:))
    }
}
