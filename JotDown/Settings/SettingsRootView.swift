//
//  SettingsRootView.swift
//  JotDown
//

import SwiftUI

enum SettingsPane: String, CaseIterable, Identifiable {
    case general = "General"
    case saving = "Saving"
    case permissions = "Permissions"
    case editor = "Editor"
    case hotkeys = "Hotkeys"
    case about = "About"
    #if DEBUG
    case developer = "Developer"
    #endif

    var id: String { rawValue }

    /// The sidebar's sections, each set apart from the next
    static var groups: [[SettingsPane]] {
        var groups: [[SettingsPane]] = [
            [.general],
            [.saving, .permissions],
            [.editor, .hotkeys],
            [.about]
        ]
        #if DEBUG
        groups.append([.developer])
        #endif
        return groups
    }

    /// The page a row which needs attention is on: the permissions are on their own page
    static func page(forRow row: String?) -> SettingsPane {
        row.flatMap(AutomationTarget.init(rawValue:)) == nil ? .saving : .permissions
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .saving: "square.and.arrow.down"
        case .permissions: "lock.shield"
        case .editor: "pencil.line"
        case .hotkeys: "keyboard"
        case .about: "info.circle"
        #if DEBUG
        case .developer: "hammer"
        #endif
        }
    }
}

/// The settings window: a sidebar and the pane it selects
struct SettingsRootView: View {
    @ObservedObject var settings: SettingsStore
    let destinations: DestinationRegistry
    let updater: UpdaterService
    let showWelcome: () -> Void
    @ObservedObject var navigator: SettingsNavigator

    init(settings: SettingsStore, destinations: DestinationRegistry, updater: UpdaterService, navigator: SettingsNavigator? = nil, showWelcome: @escaping () -> Void = {}) {
        self.settings = settings
        self.destinations = destinations
        self.updater = updater
        self.showWelcome = showWelcome
        _navigator = ObservedObject(wrappedValue: navigator ?? SettingsNavigator())
    }

    @State private var visibility: NavigationSplitViewVisibility = .all

    var body: some View {
        NavigationSplitView(columnVisibility: $visibility) {
            List(selection: $navigator.pane) {
                ForEach(Array(SettingsPane.groups.enumerated()), id: \.offset) { _, panes in
                    Section {
                        ForEach(panes) { pane in
                            Label(pane.rawValue, systemImage: pane.symbol)
                                .tag(pane)
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(212)
            .accessibilityLabel("Settings sections")
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    switch navigator.pane ?? .general {
                    case .general: GeneralPane(updater: updater)
                    case .editor: EditorPane(settings: settings)
                    case .hotkeys: HotkeysPane()
                    case .saving: SavingPane(destinations: destinations, settings: settings)
                    case .permissions: PermissionsPane(destinations: destinations, settings: settings)
                    case .about: AboutView()
                    #if DEBUG
                    case .developer: DeveloperPane(showWelcome: showWelcome)
                    #endif
                    }
                }
                .padding(.horizontal, 30)
                .padding(.top, 14)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .onChange(of: navigator.pane) { _, pane in
            // Choosing a page changes nothing VoiceOver is looking at, so say which one it is
            if let pane { SystemAnnouncer().announce(AccessibilityText.settingsPane(pane.rawValue)) }
        }
        // Pages scroll under the title bar, which needs the system's toolbar background to stay readable
        .toolbarBackground(.visible, for: .windowToolbar)
        // The system's own toggle does not show in this window (the title bar is not a full toolbar), so ours stands in for it.
        // It is the only one, and it follows a drag of the sidebar edge
        .toolbar(removing: .sidebarToggle)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button {
                    withAnimation { visibility = visibility == .detailOnly ? .all : .detailOnly }
                } label: {
                    Label("Toggle Sidebar", systemImage: "sidebar.leading")
                }
                .help("Show or hide the sidebar")
            }
        }
        .environment(\.settingsFocus, navigator.focus)
        .frame(minWidth: 680, minHeight: 560)
    }
}
