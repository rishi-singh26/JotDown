//
//  SettingsRootView.swift
//  JotDown
//

import SwiftUI

enum SettingsPane: String, CaseIterable, Identifiable {
    case general = "General"
    case destination = "Destination"
    case about = "About"

    var id: String { rawValue }

    var icon: some View {
        switch self {
        case .general:
            AppTile(systemImage: "gearshape.fill", fill: AnyShapeStyle(Color(hex: 0x8E8E93)), foreground: .white)
        case .destination:
            AppTile(systemImage: "note.text")
        case .about:
            AppTile(systemImage: "info", fill: AnyShapeStyle(Color(hex: 0x8E8E93)), foreground: .white)
        }
    }
}

/// The settings window: a sidebar and the pane it selects
struct SettingsRootView: View {
    @ObservedObject var settings: SettingsStore
    let destinations: DestinationRegistry
    let updater: UpdaterService

    @State private var selection: SettingsPane? = .general
    @State private var visibility: NavigationSplitViewVisibility = .all

    var body: some View {
        NavigationSplitView(columnVisibility: $visibility) {
            List(SettingsPane.allCases, selection: $selection) { pane in
                Label { Text(pane.rawValue) } icon: { pane.icon }
                    .tag(pane)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(212)
            .accessibilityLabel("Settings sections")
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text((selection ?? .general).rawValue)
                        .font(.system(size: 20, weight: .bold))
                        .accessibilityAddTraits(.isHeader)
                    switch selection ?? .general {
                    case .general: GeneralPane(settings: settings, updater: updater)
                    case .destination: DestinationPane(destinations: destinations, settings: settings)
                    case .about: AboutView()
                    }
                }
                .padding(.horizontal, 30)
                .padding(.top, 14)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        // The system's own toggle is replaced, so there is exactly one and it follows a drag of the sidebar edge
        .toolbar(removing: .sidebarToggle)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    withAnimation { visibility = visibility == .detailOnly ? .all : .detailOnly }
                } label: {
                    Label("Toggle Sidebar", systemImage: "sidebar.leading")
                }
                .help("Show or hide the sidebar")
            }
        }
        .frame(minWidth: 680, minHeight: 560)
    }
}
