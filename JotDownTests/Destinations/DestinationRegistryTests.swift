import XCTest
@testable import JotDown

@MainActor
final class DestinationRegistryTests: XCTestCase {
    private var store: TestStore!

    override func setUp() async throws {
        store = TestStore()
    }

    override func tearDown() async throws {
        store.remove()
    }

    private func makeRegistry() -> DestinationRegistry {
        DestinationRegistry([FakeDestination(id: "first"), FakeDestination(id: "second")], settings: store.settings)
    }

    func testUsesTheFirstDestinationByDefault() {
        XCTAssertEqual(makeRegistry().current.id, "first")
    }

    func testUsesTheChosenDestination() {
        store.settings.defaultDestinationID = "second"
        XCTAssertEqual(makeRegistry().current.id, "second")
    }

    func testAnUnknownChoiceFallsBackToTheFirst() {
        store.settings.defaultDestinationID = "removed"
        XCTAssertEqual(makeRegistry().current.id, "first")
    }

    func testTheAppSavesToAppleNotes() {
        let container = AppContainer(defaults: store.defaults, runner: FakeScriptRunner())
        XCTAssertEqual(container.destinations.current.id, "appleNotes")
        XCTAssertEqual(container.editor.destinationName, "Notes")
    }
}
