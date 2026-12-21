//
//  WelcomeWindowController.swift
//  JotDown
//

import AppKit
import SwiftUI

@MainActor
final class WelcomeWindowController: NSWindowController, NSWindowDelegate {
    let model: WelcomeModel
    private let onFinish: @MainActor () -> Void
    private let onClose: @MainActor () -> Void

    /// `onClose` runs however the window closes; `onFinish` only after "Get Started"
    init(model: WelcomeModel, onFinish: @escaping @MainActor () -> Void = {}, onClose: @escaping @MainActor () -> Void) {
        self.model = model
        self.onFinish = onFinish
        self.onClose = onClose
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: WelcomeView.size),
                              styleMask: [.titled, .closable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.title = "Welcome to \(AppConstants.appName)"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        super.init(window: window)
        let content = NSHostingController(rootView: WelcomeView(model: model, getStarted: { [weak self] in
            // Closing lets go of this controller, which still has to report that the welcome is done
            guard let self else { return }
            self.window?.close()
            self.onFinish()
        }))
        window.contentViewController = content
        // The content decides the size. Centering before it is known puts the window in the wrong place,
        // and it then jumps when it is shown
        window.setContentSize(content.view.fittingSize)
        window.center()
        window.delegate = self
        model.bringForward = { [weak window] in
            NSApp.activate(ignoringOtherApps: true)
            window?.makeKeyAndOrderFront(nil)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func windowWillClose(_ notification: Notification) {
        model.isClosed = true
        onClose()
    }
}
