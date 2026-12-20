//
//  PermissionsPane.swift
//  JotDown
//

import SwiftUI

/// What the current destination needs the user to allow in macOS
struct PermissionsPane: View {
    let destinations: DestinationRegistry
    /// Observed so the pane follows a destination chosen elsewhere
    @ObservedObject var settings: SettingsStore

    var body: some View {
        if let configurable = destinations.current as? any ConfigurableDestination {
            configurable.permissionsView
        }
    }
}
