@testable import JotDown

/// A destination which is not Apple Notes, to show the editor does not depend on it
@MainActor
final class FakeDestination: NoteDestination {
    let id: String
    let name: String
    let failureHint = "Check the fake"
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
