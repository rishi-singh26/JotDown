import XCTest
import SwiftUI
@testable import JotDown

/// The popover opens with the size the user chose
@MainActor
final class StatusItemSizeTests: XCTestCase {
    private var store: TestStore!
    private var container: AppContainer!
    private var controller: StatusItemController!
    private let bigScreen = CGRect(x: 0, y: 0, width: 2560, height: 1400)

    override func setUp() async throws {
        store = TestStore()
        container = AppContainer(defaults: store.defaults, runner: FakeScriptRunner())
        controller = makeController()
    }

    override func tearDown() async throws {
        controller.popover.close()
        NSStatusBar.system.removeStatusItem(controller.statusItem)
        controller = nil
        store.remove()
    }

    private func makeController() -> StatusItemController {
        StatusItemController(
            content: NSHostingController(rootView: QuickPadView(settings: container.settings, model: container.editor)),
            size: { [unowned self] in container.settings.popupSize.size }
        )
    }

    // MARK: - The size it is given
    func testItStartsWithTheChosenSize() {
        XCTAssertEqual(controller.popover.contentSize, PopupSize.standard.size, "Nothing chosen: what it always was")
        XCTAssertEqual(controller.popover.contentSize, CGSize(width: 600, height: 450))
    }

    func testItStartsWithASizeChosenEarlier() {
        container.settings.popupSize = PopupSize(width: .wide, height: .tall)
        let other = makeController()
        defer { NSStatusBar.system.removeStatusItem(other.statusItem) }

        XCTAssertEqual(other.popover.contentSize, CGSize(width: 760, height: 580))
    }

    func testAChangedChoiceIsPickedUpWithoutANewController() {
        container.settings.popupSize = PopupSize(width: .compact, height: .short)
        controller.applySize(visibleFrame: bigScreen)
        XCTAssertEqual(controller.popover.contentSize, CGSize(width: 480, height: 360))

        container.settings.popupSize = PopupSize(width: .wide, height: .regular)
        controller.applySize(visibleFrame: bigScreen)
        XCTAssertEqual(controller.popover.contentSize, CGSize(width: 760, height: 450))
    }

    func testASmallScreenShrinksThePopupButNotTheChoice() {
        container.settings.popupSize = PopupSize(width: .wide, height: .tall)

        controller.applySize(visibleFrame: CGRect(x: 0, y: 0, width: 700, height: 500))

        XCTAssertEqual(controller.popover.contentSize, CGSize(width: 652, height: 468))
        XCTAssertEqual(container.settings.popupSize, PopupSize(width: .wide, height: .tall), "The choice is kept")
    }

    func testABigScreenAfterASmallOneGivesTheFullSizeBack() {
        container.settings.popupSize = PopupSize(width: .wide, height: .tall)
        controller.applySize(visibleFrame: CGRect(x: 0, y: 0, width: 700, height: 500))

        controller.applySize(visibleFrame: bigScreen)

        XCTAssertEqual(controller.popover.contentSize, CGSize(width: 760, height: 580))
    }

    func testAnEmptyScreenNeverMakesItSmallerThanTheEditorCanLayOut() {
        container.settings.popupSize = PopupSize(width: .compact, height: .short)

        controller.applySize(visibleFrame: CGRect(x: 0, y: 0, width: 300, height: 200))

        XCTAssertEqual(controller.popover.contentSize, CGSize(width: 400, height: 300))
    }

    // MARK: - The real popover
    func testTheShownPopoverHasTheChosenSizeEachTimeItOpens() async throws {
        let anchor = NSWindow(contentRect: NSRect(x: 300, y: 500, width: 400, height: 200), styleMask: [.titled], backing: .buffered, defer: false)
        anchor.isReleasedWhenClosed = false
        anchor.orderFront(nil)
        defer { anchor.close() }
        let view = try XCTUnwrap(anchor.contentView)

        for choice in [PopupSize(width: .compact, height: .short), PopupSize(width: .wide, height: .tall), .standard] {
            container.settings.popupSize = choice
            controller.applySize(visibleFrame: bigScreen)
            controller.popover.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
            for _ in 0..<30 where !controller.popover.isShown { try await Task.sleep(for: .milliseconds(100)) }
            try XCTSkipUnless(controller.popover.isShown, "the popover did not open")
            try await Task.sleep(for: .milliseconds(500))

            let content = try XCTUnwrap(controller.popover.contentViewController?.view)
            XCTAssertEqual(content.frame.size, choice.size, choice.label)

            controller.popover.close()
            try await Task.sleep(for: .milliseconds(200))
        }
    }
}
