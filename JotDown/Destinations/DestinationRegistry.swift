//
//  DestinationRegistry.swift
//  JotDown
//

/// The available destinations and the one the user saves to
@MainActor
struct DestinationRegistry {
    let destinations: [any NoteDestination]
    private let settings: SettingsStore

    /// The first destination is used until the user chooses another
    init(_ destinations: [any NoteDestination], settings: SettingsStore) {
        precondition(!destinations.isEmpty, "At least one destination is needed")
        self.destinations = destinations
        self.settings = settings
    }

    var current: any NoteDestination {
        destinations.first { $0.id == settings.defaultDestinationID } ?? destinations[0]
    }
}
