import XCTest
import SwiftUI
import KeyboardShortcuts
@testable import JotDown

@MainActor
final class SettingsTests: XCTestCase {
    private var store: TestStore!
    private var container: AppContainer!

    override func setUp() async throws {
        store = TestStore()
        container = AppContainer(defaults: store.defaults, runner: FakeScriptRunner())
    }

    override func tearDown() async throws {
        store.remove()
    }

    func testSettingsWindowHostsTheSidebar() throws {
        let controller = SettingsWindowController(
            settings: container.settings,
            destinations: container.destinations,
            updater: container.updater
        )
        XCTAssertTrue(controller.window?.contentViewController is NSHostingController<SettingsRootView>)
        XCTAssertEqual(SettingsPane.allCases.map(\.rawValue), ["General", "Destination", "About"])
    }

    func testSettingsWindowToolbarHasOneSidebarToggle() async throws {
        let controller = SettingsWindowController(
            settings: container.settings,
            destinations: container.destinations,
            updater: container.updater
        )
        let window = try XCTUnwrap(controller.window)
        window.orderFront(nil)
        defer { window.close() }
        try await Task.sleep(for: .milliseconds(500))

        let toolbar = try XCTUnwrap(window.toolbar, "SwiftUI did not install a toolbar")
        let described = "Toolbar items: \(toolbar.items.map { "\($0.itemIdentifier.rawValue)/\($0.label)" })"
        XCTAssertEqual(toolbar.items.filter { $0.label == "Toggle Sidebar" }.count, 1, described)
        XCTAssertTrue(toolbar.items.filter { $0.itemIdentifier == .toggleSidebar }.isEmpty, "The system's toggle would be a second one. \(described)")
    }

    func testViewsRender() {
        assertRenders(SettingsRootView(settings: container.settings, destinations: container.destinations, updater: container.updater))
        assertRenders(GeneralPane(settings: container.settings, updater: container.updater))
        assertRenders(DestinationPane(destinations: container.destinations, settings: container.settings))
        assertRenders(AppleNotesSettingsView(destination: AppleNotesDestination(settings: store.notesSettings, runner: FakeScriptRunner())))
        assertRenders(AboutView())
        assertRenders(WelcomeView(getStarted: {}))
        assertRenders(QuickPadView(settings: container.settings, model: container.editor))
        assertRenders(QuickPadView(settings: container.settings, model: container.editor, isWindow: true))
    }

    private func assertRenders(_ view: some View, file: StaticString = #filePath, line: UInt = #line) {
        let window = NSWindow(contentViewController: NSHostingController(rootView: view.frame(width: 600, height: 500)))
        window.isReleasedWhenClosed = false
        window.orderFront(nil)
        window.layoutIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        XCTAssertGreaterThan(window.contentView?.fittingSize.height ?? 0, 0, file: file, line: line)
        window.close()
    }

    func testConstants() {
        XCTAssertNotNil(URL(string: AppleNotesDestination.shortcutURL))
        XCTAssertNotNil(KeyboardShortcuts.Name.toggleMenuBarPopup.defaultShortcut)
        XCTAssertNotNil(KeyboardShortcuts.Name.toggleJotDownWindow.defaultShortcut)
    }
}
