//
//  UpdaterService.swift
//  JotDown
//

import Sparkle

/// App updates through Sparkle
@MainActor
final class UpdaterService {
    private var controller: SPUStandardUpdaterController?

    func start() {
        controller = SPUStandardUpdaterController(
            startingUpdater: !AppEnvironment.isTesting,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
    }

    var automaticallyChecksForUpdates: Bool {
        get { controller?.updater.automaticallyChecksForUpdates ?? false }
        set { controller?.updater.automaticallyChecksForUpdates = newValue }
    }

    var lastCheckDate: Date? {
        controller?.updater.lastUpdateCheckDate
    }

    func checkForUpdates() {
        controller?.checkForUpdates(nil)
    }
}
