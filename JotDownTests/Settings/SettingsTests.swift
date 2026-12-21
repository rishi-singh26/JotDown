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
        #if DEBUG
        XCTAssertEqual(SettingsPane.allCases.map(\.rawValue), ["General", "Saving", "Permissions", "Editor", "Hotkeys", "About", "Developer"])
        #else
        XCTAssertEqual(SettingsPane.allCases.map(\.rawValue), ["General", "Saving", "Permissions", "Editor", "Hotkeys", "About"])
        #endif
    }

    #if DEBUG
    func testTheDeveloperPaneIsLastAndHasItsOwnIcon() {
        XCTAssertEqual(SettingsPane.allCases.last, .developer)
        XCTAssertEqual(SettingsPane.developer.symbol, "hammer")
        XCTAssertEqual(Set(SettingsPane.allCases.map(\.symbol)).count, SettingsPane.allCases.count)
    }

    func testTheDeveloperPaneRendersAndCanBeOpened() {
        let navigator = SettingsNavigator()
        navigator.show(.developer)
        assertRenders(DeveloperPane(reset: DeveloperReset(defaults: store.defaults), showWelcome: {}), height: 600)
        assertRenders(SettingsRootView(settings: container.settings, destinations: container.destinations, updater: container.updater, navigator: navigator))
    }
    #endif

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

    func testTheWindowShowsThePageNameInsteadOfThePageDrawingIt() async throws {
        let navigator = container.settingsNavigator
        navigator.reset()
        let controller = SettingsWindowController(
            settings: container.settings,
            destinations: container.destinations,
            updater: container.updater,
            navigator: navigator
        )
        let window = try XCTUnwrap(controller.window)
        window.orderFront(nil)
        defer { window.close(); navigator.reset() }

        XCTAssertEqual(window.titleVisibility, .visible, "The title is shown in the toolbar area")
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertEqual(window.title, "General")

        for pane in SettingsPane.allCases {
            navigator.show(pane)
            try await Task.sleep(for: .milliseconds(300))
            XCTAssertEqual(window.title, pane.rawValue)
        }
    }

    func testTheSidebarGroupsTheTiles() {
        var expected: [[SettingsPane]] = [[.general], [.saving, .permissions], [.editor, .hotkeys], [.about]]
        #if DEBUG
        expected.append([.developer])
        #endif

        XCTAssertEqual(SettingsPane.groups, expected)
        XCTAssertEqual(SettingsPane.groups.flatMap { $0 }, SettingsPane.allCases, "Every page is in exactly one group, in order")
    }

    func testRowsGoToThePageTheyAreOn() {
        XCTAssertEqual(SettingsPane.page(forRow: AutomationTarget.notes.rawValue), .permissions)
        XCTAssertEqual(SettingsPane.page(forRow: AutomationTarget.shortcutsEvents.rawValue), .permissions)
        XCTAssertEqual(SettingsPane.page(forRow: AppleNotesDestination.shortcutFocus), .saving)
        XCTAssertEqual(SettingsPane.page(forRow: nil), .saving)
    }

    func testViewsRender() {
        assertRenders(SettingsRootView(settings: container.settings, destinations: container.destinations, updater: container.updater))
        let attention = SettingsNavigator()
        attention.show(.permissions, focus: AutomationTarget.notes.rawValue)
        assertRenders(SettingsRootView(settings: container.settings, destinations: container.destinations, updater: container.updater, navigator: attention))
        assertRenders(GeneralPane(updater: container.updater))
        assertRenders(EditorPane(settings: container.settings))
        assertRenders(HotkeysPane())
        assertRenders(SavingPane(destinations: container.destinations, settings: container.settings))
        assertRenders(PermissionsPane(destinations: container.destinations, settings: container.settings))
        assertRenders(AppleNotesSettingsView(
            destination: AppleNotesDestination(settings: store.notesSettings, runner: FakeScriptRunner())
        ))
        assertRenders(AppleNotesPermissionsView(
            destination: AppleNotesDestination(settings: store.notesSettings, runner: FakeScriptRunner()),
            checker: FakeAutomationChecker(),
            shortcuts: FakeShortcutLookup()
        ))
        assertRenders(AboutView())
        let welcome = WelcomeModel(
            destination: AppleNotesDestination(settings: store.notesSettings, runner: FakeScriptRunner()),
            checker: FakeAutomationChecker(), shortcuts: FakeShortcutLookup()
        )
        for _ in WelcomeStep.allCases {
            assertRenders(WelcomeView(model: welcome, getStarted: {}), height: 700)
            welcome.next()
        }
        assertRenders(QuickPadView(settings: container.settings, model: container.editor))
        assertRenders(QuickPadView(settings: container.settings, model: container.editor, isWindow: true))
    }

    private func assertRenders(_ view: some View, height: CGFloat = 500, file: StaticString = #filePath, line: UInt = #line) {
        let window = NSWindow(contentViewController: NSHostingController(rootView: view.frame(width: 600, height: height)))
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
