//
//  StatusMessage.swift
//  JotDown
//

import SwiftUI

/// The line of feedback under the editor
enum StatusMessage: Equatable {
    case readyToWrite
    case typing
    case nothingToSave
    case saving(destination: String)
    /// `destination` is where the note went, such as "Notes › JotDown"
    case saved(destination: String)
    case savedWithWarning(String)
    case saveFailed
    case actionRequired
    case timedOut

    var text: String {
        switch self {
        case .readyToWrite: "Ready to write"
        case .typing: "Typing · Draft kept until sent"
        case .nothingToSave: "Nothing to save"
        case .saving(let destination): "Sending to \(destination)…"
        case .saved(let destination): "Saved to \(destination)"
        case .savedWithWarning(let warning): warning
        case .saveFailed: "Save failed"
        case .actionRequired: "Action required"
        case .timedOut: "Timed out"
        }
    }

    var color: Color {
        switch self {
        case .readyToWrite: Theme.secondaryText
        case .typing, .saving: Theme.statusBlue
        case .saved: Theme.statusGreen
        case .nothingToSave, .savedWithWarning, .actionRequired: Theme.statusOrange
        case .saveFailed, .timedOut: Theme.statusRed
        }
    }
}
