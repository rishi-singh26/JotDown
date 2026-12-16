//
//  AppEnvironment.swift
//  JotDown
//

import Foundation

/// Keeps unit tests, which run inside the app, away from the user's real data
enum AppEnvironment {
    static let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    static let windowAutosaveName = isTesting ? "JotDownWindowTests" : "JotDownWindow"

    static var defaults: UserDefaults {
        guard isTesting else { return .standard }
        return UserDefaults(suiteName: "in.rishisingh.JotDown.tests") ?? .standard
    }
}
