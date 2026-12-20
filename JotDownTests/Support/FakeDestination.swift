import Combine
@testable import JotDown

/// A destination which is not Apple Notes, to show the editor does not depend on it
@MainActor
final class FakeDestination: NoteDestination {
    let id: String
    let name: String
    private(set) var notes: [Note] = []
    var result: Result<SaveReceipt, Error> = .success(SaveReceipt())

    init(id: String = "fake", name: String = "Fake") {
        self.id = id
        self.name = name
    }

    func save(_ note: Note) async throws -> SaveReceipt {
        notes.append(note)
        return try result.get()
    }
}

/// A destination with several ways of saving, some of which are blocked, like Apple Notes
@MainActor
final class FakeMethodDestination: NoteDestination {
    let id = "methods"
    let name = "Methods"
    private(set) var notes: [Note] = []
    private(set) var selected: String
    /// What stops a method from working
    var blocked: [String: Recovery] = [:]
    /// Tells the editor something changed, as the settings of a real destination do
    let changeSubject = PassthroughSubject<Void, Never>()

    init(selected: String = "first") {
        self.selected = selected
    }

    var saveMethods: [SaveMethod] { [SaveMethod(id: "first", title: "First"), SaveMethod(id: "second", title: "Second")] }
    var currentSaveMethodID: String? { selected }
    func selectSaveMethod(id: String) { selected = id }
    func readiness(ofMethod id: String) -> Recovery? { blocked[id] }
    var changes: AnyPublisher<Void, Never> { changeSubject.eraseToAnyPublisher() }

    func save(_ note: Note) async throws -> SaveReceipt {
        if let recovery = blocked[selected] { throw DestinationError.actionRequired(recovery) }
        notes.append(note)
        return SaveReceipt()
    }
}
