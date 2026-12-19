//
//  ConfigurableDestination.swift
//  JotDown
//

import SwiftUI

/// A destination with settings of its own
@MainActor
protocol ConfigurableDestination: NoteDestination {
    /// Shown in the Destination settings, below the destination's name
    var settingsView: AnyView { get }
}
