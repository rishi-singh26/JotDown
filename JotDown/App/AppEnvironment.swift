//
//  AppEnvironment.swift
//  JotDown
//

import Foundation

/// Keeps unit tests, which run inside the app, away from the user's real data
enum AppEnvironment {
    static let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    /// UI tests start the app in a process of its own, where only a launch argument tells them apart
    static let isUITesting = CommandLine.arguments.contains("-uitesting")

    /// Test processes run in parallel and share `UserDefaults.standard`, so each needs its own name
    static let windowAutosaveName = isTesting
        ? "JotDownWindowTests-\(ProcessInfo.processInfo.processIdentifier)"
        : "JotDownWindow"

    static var defaults: UserDefaults {
        guard isTesting else { return .standard }
        return UserDefaults(suiteName: "in.rishisingh.JotDown.tests") ?? .standard
    }
}
