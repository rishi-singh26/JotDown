//
//  AboutWindowController.swift
//  JotDown
//

import AppKit
import SwiftUI

/// The window which says what the app is, which version it is and where to reach its developer
@MainActor
final class AboutWindowController: NSWindowController, NSWindowDelegate {
    private let onClose: @MainActor () -> Void

    init(info: AboutInfo = .current, onClose: @escaping @MainActor () -> Void = {}) {
        self.onClose = onClose

        let view = AboutView(info: info)
            .padding(24)
            .frame(width: 440)
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = "About \(AppConstants.appName)"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.center()

        super.init(window: window)
        window.delegate = self
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func windowWillClose(_ notification: Notification) {
        onClose()
    }
}
