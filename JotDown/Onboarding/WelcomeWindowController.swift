//
//  WelcomeWindowController.swift
//  JotDown
//

import AppKit
import SwiftUI

@MainActor
final class WelcomeWindowController: NSWindowController, NSWindowDelegate {
    private let onClose: @MainActor () -> Void

    init(settings: AppleNotesSettings, onClose: @escaping @MainActor () -> Void) {
        self.onClose = onClose
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 624),
                              styleMask: [.titled, .closable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.title = "Welcome to \(AppConstants.appName)"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        super.init(window: window)
        let content = NSHostingController(rootView: WelcomeView(settings: settings, getStarted: { [weak self] in
            self?.window?.close()
        }))
        window.contentViewController = content
        // The content decides the size. Centering before it is known puts the window in the wrong place,
        // and it then jumps when it is shown
        window.setContentSize(content.view.fittingSize)
        window.center()
        window.delegate = self
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func windowWillClose(_ notification: Notification) {
        onClose()
    }
}
