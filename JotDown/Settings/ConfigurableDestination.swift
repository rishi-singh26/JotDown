//
//  ConfigurableDestination.swift
//  JotDown
//

import AppKit

/// A tab a destination adds to the settings window
struct SettingsTab {
    let label: String
    let title: String
    let image: NSImage?
    let content: NSViewController
}

/// A destination with settings of its own
@MainActor
protocol ConfigurableDestination: NoteDestination {
    /// A new tab, with a new view controller, on every call
    var settingsTab: SettingsTab { get }
}
