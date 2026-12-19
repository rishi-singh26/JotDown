//
//  DestinationPane.swift
//  JotDown
//

import SwiftUI

struct DestinationPane: View {
    let destinations: DestinationRegistry
    /// Observed so the pane follows a destination chosen elsewhere
    @ObservedObject var settings: SettingsStore

    @Environment(\.openURL) private var openURL

    var body: some View {
        let destination = destinations.current
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                AppTile(systemImage: destination.symbolName, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(destination.displayName).font(.system(size: 14, weight: .semibold))
                    Text(destination.summary)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondaryText)
                }
                Spacer()
                if let bundleID = destination.openAppBundleID,
                   let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                    Button("Show in \(destination.name)") { NSWorkspace.shared.open(url) }
                        .buttonStyle(PillButtonStyle())
                }
            }
            .padding(14)
            .background(Theme.groupFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            if let configurable = destination as? any ConfigurableDestination {
                configurable.settingsView
            }
        }
    }
}
