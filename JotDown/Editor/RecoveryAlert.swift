//
//  RecoveryAlert.swift
//  JotDown
//

import AppKit

/// Tells the user how to fix what stopped a save
enum RecoveryAlert {
    @MainActor
    static func show(_ recovery: Recovery) {
        let alert = NSAlert()
        alert.messageText = recovery.title
        alert.informativeText = recovery.instructions
        alert.alertStyle = .informational
        alert.addButton(withTitle: recovery.actionTitle)
        alert.addButton(withTitle: "OK")

        if alert.runModal() == .alertFirstButtonReturn, let url = recovery.actionURL {
            NSWorkspace.shared.open(url)
        }
    }
}
