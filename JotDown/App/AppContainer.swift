//
//  AppContainer.swift
//  JotDown
//

import Foundation

/// Creates the app's objects and connects them. A new destination is added here.
@MainActor
final class AppContainer {
    let settings: SettingsStore
    let destinations: DestinationRegistry
    let appleNotesSettings: AppleNotesSettings
    let appleNotes: AppleNotesDestination
    let settingsNavigator = SettingsNavigator()
    let editor: NoteEditorModel
    let updater = UpdaterService()

    init(defaults: UserDefaults = AppEnvironment.defaults, runner: any ScriptRunning = OSAScriptRunner()) {
        settings = SettingsStore(defaults: defaults)

        appleNotesSettings = AppleNotesSettings(defaults: defaults)
        appleNotes = AppleNotesDestination(settings: appleNotesSettings, runner: runner)
        destinations = DestinationRegistry([appleNotes], settings: settings)

        editor = NoteEditorModel(settings: settings, destinations: destinations)
    }
}
