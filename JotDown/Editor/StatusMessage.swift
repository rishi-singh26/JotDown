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
    case saving
    case saved(destination: String)
    case savedWithWarning(String)
    case saveFailed(hint: String)
    case actionRequired(String)
    case timedOut(destination: String)

    var text: String {
        switch self {
        case .readyToWrite: "Ready to write..."
        case .typing: "Typing..."
        case .nothingToSave: "Nothing to save"
        case .saving: "Saving..."
        case .saved(let destination): "Saved to \(destination)!"
        case .savedWithWarning(let warning): warning
        case .saveFailed(let hint): "Save failed - \(hint)"
        case .actionRequired(let status): status
        case .timedOut(let destination): "Timed out - check \(destination) before retrying"
        }
    }

    var color: Color {
        switch self {
        case .readyToWrite: .secondary
        case .typing, .saving: .blue
        case .saved: .green
        case .nothingToSave, .savedWithWarning: .orange
        case .saveFailed, .actionRequired, .timedOut: .red
        }
    }
}
