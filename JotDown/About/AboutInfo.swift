//
//  AboutInfo.swift
//  JotDown
//

import Foundation

/// What the About page says about the app, read from the app's Info.plist
struct AboutInfo: Equatable {
    let version: String
    let build: String?
    /// Nil when the app declares none
    let copyright: String?

    init(version: String, build: String?, copyright: String? = nil) {
        self.version = version
        self.build = build
        self.copyright = copyright
    }

    /// Reads the keys of an Info.plist
    init(infoDictionary: [String: Any]?) {
        let copyright = (infoDictionary?["NSHumanReadableCopyright"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.init(
            version: infoDictionary?["CFBundleShortVersionString"] as? String ?? "",
            build: infoDictionary?["CFBundleVersion"] as? String,
            copyright: copyright?.isEmpty == false ? copyright : nil
        )
    }

    /// "Version 1.1.0 (42)", or without the build when the app has none
    var versionText: String {
        let base = version.isEmpty ? "Version unknown" : "Version \(version)"
        guard let build, !build.isEmpty else { return base }
        return "\(base) (\(build))"
    }

    static var current: AboutInfo { AboutInfo(infoDictionary: Bundle.main.infoDictionary) }
}
