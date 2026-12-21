//
//  HelpActions.swift
//  JotDown
//

import AppKit

/// Where the app points to on the web
enum AppLinks {
    static let website = URL(string: "https://jotdown.rishisingh.in")!
    static let privacyPolicy = URL(string: "https://jotdown.rishisingh.in/privacy-policy.html")!
    static let email = "email@rishisingh.in"
}

/// What the Help menu does
@MainActor
struct HelpActions {
    var open: @MainActor (URL) -> Bool = { NSWorkspace.shared.open($0) }
    /// Whether the user wants their mail app opened
    var confirmsReport: @MainActor () -> Bool = HelpActions.askToOpenMail
    /// Gives the address when no app could open the email
    var offerAddress: @MainActor (String) -> Void = HelpActions.showAddress
    var info = AboutInfo.current
    var systemVersion = ProcessInfo.processInfo.operatingSystemVersionString

    func openWebsite() {
        _ = open(AppLinks.website)
    }

    func openPrivacyPolicy() {
        _ = open(AppLinks.privacyPolicy)
    }

    func reportIssue() {
        guard confirmsReport() else { return }
        guard let url = Self.reportURL(info: info, systemVersion: systemVersion), open(url) else {
            offerAddress(AppLinks.email)
            return
        }
    }

    /// An email with the versions, which the user sees before sending. No note text is included
    static func reportURL(info: AboutInfo, systemVersion: String) -> URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = AppLinks.email
        components.queryItems = [
            URLQueryItem(name: "subject", value: "\(AppConstants.appName) issue"),
            URLQueryItem(name: "body", value: "Describe the issue:\r\n\r\n\r\n\(AppConstants.appName) \(info.versionText)\r\nmacOS \(systemVersion)")
        ]
        return components.url
    }

    private static func askToOpenMail() -> Bool {
        let alert = NSAlert()
        alert.messageText = "Report an issue by email?"
        alert.informativeText = "Your mail app opens with an email to \(AppLinks.email), with the app and macOS versions filled in. Nothing is sent until you send it."
        alert.addButton(withTitle: "Open Mail")
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }

    private static func showAddress(_ address: String) {
        let alert = NSAlert()
        alert.messageText = "Couldn’t open a mail app"
        alert.informativeText = "Send your report to \(address)."
        alert.addButton(withTitle: "Copy Address")
        alert.addButton(withTitle: "Close")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(address, forType: .string)
    }
}
