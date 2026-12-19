//
//  SettingsWindowController.swift
//  JotDown
//
//  Created by Rishi Singh on 20/06/25.
//

import Cocoa
import SwiftUI

class SettingsWindowController: NSWindowController, NSWindowDelegate {
    
    private let onClose: @MainActor () -> Void
    
    init(
        settings: SettingsStore,
        destinations: DestinationRegistry,
        updater: UpdaterService,
        onClose: @escaping @MainActor () -> Void = {}
    ) {
        self.onClose = onClose
        let content = NSHostingController(rootView: SettingsRootView(settings: settings, destinations: destinations, updater: updater))
        
        let window = NSWindow(contentViewController: content)
        window.title = "Settings"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.setContentSize(NSSize(width: 780, height: 640))
        window.minSize = NSSize(width: 680, height: 560)
        window.isReleasedWhenClosed = false
        window.center()
        
        super.init(window: window)
        window.delegate = self
    }
    
    func windowWillClose(_ notification: Notification) {
        onClose()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
