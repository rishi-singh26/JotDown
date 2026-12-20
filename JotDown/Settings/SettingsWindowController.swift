//
//  SettingsWindowController.swift
//  JotDown
//
//  Created by Rishi Singh on 20/06/25.
//

import Cocoa
import SwiftUI
import Combine

class SettingsWindowController: NSWindowController, NSWindowDelegate {
    
    private let onClose: @MainActor () -> Void
    private var titleObservation: AnyCancellable?
    
    init(
        settings: SettingsStore,
        destinations: DestinationRegistry,
        updater: UpdaterService,
        navigator: SettingsNavigator? = nil,
        showWelcome: @escaping () -> Void = {},
        onClose: @escaping @MainActor () -> Void = {}
    ) {
        self.onClose = onClose
        let navigator = navigator ?? SettingsNavigator()
        let content = NSHostingController(rootView: SettingsRootView(settings: settings, destinations: destinations, updater: updater, navigator: navigator, showWelcome: showWelcome))
        
        let window = NSWindow(contentViewController: content)
        window.title = "Settings"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titleVisibility = .visible
        window.titlebarAppearsTransparent = false
        window.setContentSize(NSSize(width: 940, height: 640))
        window.minSize = NSSize(width: 680, height: 560)
        window.isReleasedWhenClosed = false
        window.center()
        
        super.init(window: window)
        window.delegate = self

        // The pages no longer draw their own heading; the window shows the name of the page instead
        titleObservation = navigator.$pane.sink { [weak window] pane in
            window?.title = (pane ?? .general).rawValue
        }
    }
    
    func windowWillClose(_ notification: Notification) {
        onClose()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
