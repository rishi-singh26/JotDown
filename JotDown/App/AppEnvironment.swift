//
//  AppEnvironment.swift
//  JotDown
//

import Foundation

/// Keeps unit tests, which run inside the app, away from the user's real data
enum AppEnvironment {
    static let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    /// Test processes run in parallel and share `UserDefaults.standard`, so each needs its own name
    static let windowAutosaveName = isTesting
        ? "JotDownWindowTests-\(ProcessInfo.processInfo.processIdentifier)"
        : "JotDownWindow"

    static var defaults: UserDefaults {
        guard isTesting else { return .standard }
        return UserDefaults(suiteName: "in.rishisingh.JotDown.tests") ?? .standard
    }
}
