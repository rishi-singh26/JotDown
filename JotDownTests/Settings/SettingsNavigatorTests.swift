import XCTest
import SwiftUI
@testable import JotDown

@MainActor
final class SettingsNavigatorTests: XCTestCase {
    func testStartsOnTheFirstPageWithNothingMarked() {
        let navigator = SettingsNavigator()

        XCTAssertEqual(navigator.pane, .general)
        XCTAssertNil(navigator.focus)
    }

    func testShowingAPageSetsPageAndRow() {
        let navigator = SettingsNavigator()

        navigator.show(.destination, focus: "notes")

        XCTAssertEqual(navigator.pane, .destination)
        XCTAssertEqual(navigator.focus, "notes")
    }

    func testShowingAPageWithoutARowClearsTheOldMark() {
        let navigator = SettingsNavigator()
        navigator.show(.destination, focus: "notes")

        navigator.show(.about)

        XCTAssertEqual(navigator.pane, .about)
        XCTAssertNil(navigator.focus)
    }

    func testResetGoesBackToTheStart() {
        let navigator = SettingsNavigator()
        navigator.show(.destination, focus: "shortcut")

        navigator.reset()

        XCTAssertEqual(navigator.pane, .general)
        XCTAssertNil(navigator.focus)
    }

    func testChoosingAPageInTheSidebarDropsTheMark() async {
        let navigator = SettingsNavigator()
        navigator.show(.destination, focus: "notes")

        navigator.pane = .general
        XCTAssertNil(navigator.focus, "Not marked on another page")
        await Task.yield()
        navigator.pane = .destination

        XCTAssertNil(navigator.focus, "The mark belongs to the visit the user was sent on")
    }

    func testChangesArePublished() {
        let navigator = SettingsNavigator()
        var changes = 0
        let observation = navigator.objectWillChange.sink { changes += 1 }

        navigator.show(.destination, focus: "notes")
        navigator.reset()

        XCTAssertGreaterThanOrEqual(changes, 4)
        observation.cancel()
    }

    // MARK: - The mark
    func testARowIsMarkedWhileItIsTheOneAskedForAndUnresolved() {
        XCTAssertTrue(SettingsNavigator.isHighlighted(focus: "notes", row: "notes", isResolved: false))
    }

    func testTheMarkGoesAwayOnceTheProblemIsFixed() {
        XCTAssertFalse(SettingsNavigator.isHighlighted(focus: "notes", row: "notes", isResolved: true))
    }

    func testOtherRowsAreNotMarked() {
        XCTAssertFalse(SettingsNavigator.isHighlighted(focus: "notes", row: "shortcutsEvents", isResolved: false))
        XCTAssertFalse(SettingsNavigator.isHighlighted(focus: nil, row: "notes", isResolved: false))
    }

    func testTheRowNamesMatchWhatTheEditorAsksFor() {
        XCTAssertEqual(AppleNotesDestination.permissionRecovery(for: .notes).focus, AutomationTarget.notes.rawValue)
        XCTAssertEqual(AppleNotesDestination.permissionRecovery(for: .shortcutsEvents).focus, AutomationTarget.shortcutsEvents.rawValue)
        XCTAssertEqual(AppleNotesDestination.installRecovery.focus, AppleNotesDestination.shortcutFocus)
    }

    /// The sidebar changes the pane while a view updates; SwiftUI warns about anything else published then
    func testChoosingAPagePublishesOnceAndOnlyOnce() async {
        let navigator = SettingsNavigator()
        navigator.show(.destination, focus: "notes")
        var changes = 0
        let observation = navigator.objectWillChange.sink { changes += 1 }

        navigator.pane = .general
        XCTAssertEqual(changes, 1, "The pane alone is published while the change is made")

        await Task.yield()
        observation.cancel()
    }

    func testTheMarkGoesAwayWhenTheUserMovesToAnotherPage() {
        let navigator = SettingsNavigator()
        navigator.show(.destination, focus: "notes")
        XCTAssertEqual(navigator.focus, "notes")

        navigator.pane = .general

        XCTAssertNil(navigator.focus)
    }

    func testTheMarkStaysWhileTheUserIsOnThePageItWasSetFor() {
        let navigator = SettingsNavigator()
        navigator.show(.destination, focus: "notes")

        navigator.pane = .destination

        XCTAssertEqual(navigator.focus, "notes")
    }
}
