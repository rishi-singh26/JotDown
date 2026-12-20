//
//  NoteDestination.swift
//  JotDown
//

import Foundation
import Combine

/// A note on its way to a destination
struct Note: Equatable, Sendable {
    let text: String
    let monospaced: Bool
}

struct SaveReceipt: Equatable {
    /// Set when the note was saved, but not the way the user asked
    var warning: String?
}

/// Something the user has to fix in the settings before a destination can save
struct Recovery: Equatable {
    let title: String
    let message: String
    /// A few words for the status bar
    let statusText: String
    /// Which row of the destination's settings to point at, when there is one
    let focus: String?
}

/// One way a destination can save a note, such as AppleScript or a shortcut
struct SaveMethod: Identifiable, Equatable {
    let id: String
    let title: String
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
    /// The ways the destination can save, offered in the picker. Empty when there is only one
    var saveMethods: [SaveMethod] { get }
    var currentSaveMethodID: String? { get }
    func selectSaveMethod(id: String)
    /// What stops a method from working as far as is already known, or nil when it can be used.
    /// Only reads what was found out earlier; it never runs anything
    func readiness(ofMethod id: String) -> Recovery?
    /// Fires when something about the destination changes which the editor shows, such as the method
    /// being chosen in the settings
    var changes: AnyPublisher<Void, Never> { get }
    /// Throws `DestinationError` for failures the editor can explain
    func save(_ note: Note) async throws -> SaveReceipt
}

extension NoteDestination {
    var displayName: String { name }
    var location: String { "" }
    var summary: String { "Notes are saved to \(displayLocation)" }
    var symbolName: String { "note.text" }
    var openAppBundleID: String? { nil }
    var saveMethods: [SaveMethod] { [] }
    var currentSaveMethodID: String? { nil }
    func selectSaveMethod(id: String) {}
    func readiness(ofMethod id: String) -> Recovery? { nil }
    var changes: AnyPublisher<Void, Never> { Empty(completeImmediately: false).eraseToAnyPublisher() }

    /// "Notes › JotDown", or just the name
    var displayLocation: String {
        location.isEmpty ? name : "\(name) › \(location)"
    }
}
