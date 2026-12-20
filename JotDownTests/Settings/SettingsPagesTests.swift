import XCTest
import SwiftUI
@testable import JotDown

/// Which controls are on which settings page. SwiftUI's own text is not readable from outside,
/// so the pages are told apart by the native controls they hold
@MainActor
final class SettingsPagesTests: XCTestCase {
    private var store: TestStore!
    private var container: AppContainer!

    override func setUp() async throws {
        store = TestStore()
        container = AppContainer(defaults: store.defaults, runner: FakeScriptRunner())
    }

    override func tearDown() async throws {
        store.remove()
    }

    /// How many of each control a page holds
    private struct Controls: Equatable {
        var switches = 0
        var steppers = 0
        var recorders = 0
    }

    func testGeneralHasTheSwitchesForLoginAndUpdates() {
        XCTAssertEqual(controls(of: GeneralPane(updater: container.updater)), Controls(switches: 2))
    }

    func testEditorHasTheSizeStepper() {
        XCTAssertEqual(controls(of: EditorPane(settings: container.settings)), Controls(switches: 2, steppers: 1))
    }

    func testHotkeysHasBothRecorders() {
        XCTAssertEqual(controls(of: HotkeysPane()), Controls(recorders: 2))
    }

    func testTheDestinationPagesHaveNoneOfTheOtherPagesControls() {
        XCTAssertEqual(controls(of: SavingPane(destinations: container.destinations, settings: container.settings)), Controls())
        XCTAssertEqual(controls(of: PermissionsPane(destinations: container.destinations, settings: container.settings)), Controls())
    }

    func testTheWindowShowsThePageTheSidebarSelects() {
        let expected: [SettingsPane: Controls] = [
            .general: Controls(switches: 2),
            .editor: Controls(switches: 2, steppers: 1),
            .hotkeys: Controls(recorders: 2),
            .saving: Controls(),
            .permissions: Controls(),
            .about: Controls()
        ]
        for (pane, controls) in expected {
            XCTAssertEqual(page(pane), controls, "\(pane.rawValue) shows its own page")
        }
    }

    // MARK: - Counting
    private func page(_ pane: SettingsPane) -> Controls {
        let navigator = SettingsNavigator()
        navigator.show(pane)
        return controls(of: SettingsRootView(
            settings: container.settings, destinations: container.destinations, updater: container.updater, navigator: navigator
        ))
    }

    private func controls(of view: some View) -> Controls {
        let window = NSWindow(contentViewController: NSHostingController(rootView: view.frame(width: 940, height: 900)))
        window.isReleasedWhenClosed = false
        window.orderFront(nil)
        window.layoutIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))
        defer { window.close() }

        var found = Controls()
        count(window.contentView, into: &found)
        return found
    }

    private func count(_ view: NSView?, into found: inout Controls) {
        guard let view else { return }
        if view is NSSwitch { found.switches += 1 }
        if view is NSStepper { found.steppers += 1 }
        if String(describing: type(of: view)).contains("RecorderCocoa") { found.recorders += 1 }
        view.subviews.forEach { count($0, into: &found) }
    }
}
