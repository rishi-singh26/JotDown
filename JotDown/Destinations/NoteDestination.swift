//
//  NoteDestination.swift
//  JotDown
//

import Foundation

/// A note on its way to a destination
struct Note: Equatable, Sendable {
    let text: String
    let monospaced: Bool
}

struct SaveReceipt: Equatable {
    /// Set when the note was saved, but not the way the user asked
    var warning: String?
}

/// Something the user has to fix before a destination can save
struct Recovery: Equatable {
    /// Where to go and what to allow, shown under the banner's title
    let hint: String
    let actionURL: URL?
}

enum DestinationError: Error, Equatable {
    case actionRequired(Recovery)
    /// The note may or may not have been saved
    case timedOut
    case failed(String)
}

/// A place notes can be saved to
@MainActor
protocol NoteDestination: AnyObject {
    /// Stored in `UserDefaults`, so it must never change
    var id: String { get }
    /// Shown on the destination picker and in status messages
    var name: String { get }
    /// The name with its maker, for places with room such as the settings
    var displayName: String { get }
    /// Where in the destination notes end up, such as a folder. Empty when there is no such place
    var location: String { get }
    /// One line about where notes go, shown in the settings
    var summary: String { get }
    /// An SF Symbol for the destination
    var symbolName: String { get }
    /// The app to open when the user wants to look at saved notes
    var openAppBundleID: String? { get }
    /// Throws `DestinationError` for failures the editor can explain
    func save(_ note: Note) async throws -> SaveReceipt
}

extension NoteDestination {
    var displayName: String { name }
    var location: String { "" }
    var summary: String { "Notes are saved to \(displayLocation)" }
    var symbolName: String { "note.text" }
    var openAppBundleID: String? { nil }

    /// "Notes › JotDown", or just the name
    var displayLocation: String {
        location.isEmpty ? name : "\(name) › \(location)"
    }
}
