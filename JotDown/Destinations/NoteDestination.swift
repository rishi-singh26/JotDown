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
    let status: String
    let title: String
    let instructions: String
    let actionTitle: String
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
    /// Shown on the save button and in status messages
    var name: String { get }
    /// Advice shown when saving fails
    var failureHint: String { get }
    /// Throws `DestinationError` for failures the editor can explain
    func save(_ note: Note) async throws -> SaveReceipt
}
