//
//  ConfigurableDestination.swift
//  JotDown
//

import SwiftUI

/// A destination with settings of its own
@MainActor
protocol ConfigurableDestination: NoteDestination {
    /// Shown in the Saving settings, below the destination's name
    var settingsView: AnyView { get }
    /// Shown in the Permissions settings
    var permissionsView: AnyView { get }
}
