//
//  Announcer.swift
//  JotDown
//

import AppKit

/// Says something to VoiceOver users, who cannot see the status line change
@MainActor
protocol Announcing {
    func announce(_ text: String)
}

/// Speaks through VoiceOver. Does nothing when VoiceOver is off
struct SystemAnnouncer: Announcing {
    nonisolated init() {}

    func announce(_ text: String) {
        guard !text.isEmpty else { return }
        NSAccessibility.post(
            element: NSApp as Any,
            notification: .announcementRequested,
            userInfo: [
                .announcement: text,
                // The editor is busy echoing typed characters; a normal announcement could be dropped
                .priority: NSAccessibilityPriorityLevel.high.rawValue
            ]
        )
    }
}
