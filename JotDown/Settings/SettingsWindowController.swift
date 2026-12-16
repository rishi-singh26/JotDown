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
        let tabViewController = SettingsTabViewController(settings: settings, destinations: destinations, updater: updater)
        
        let window = NSWindow(contentViewController: tabViewController)
        window.title = "Settings"
        window.setContentSize(NSSize(width: 480, height: 520))
        window.minSize = NSSize(width: 480, height: 520)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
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

class SettingsTabViewController: NSTabViewController {
    
    private let settings: SettingsStore
    private let destinations: DestinationRegistry
    private let updater: UpdaterService
    
    init(settings: SettingsStore, destinations: DestinationRegistry, updater: UpdaterService) {
        self.settings = settings
        self.destinations = destinations
        self.updater = updater
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        tabStyle = .toolbar
        
        addSettingsTab()
        addDestinationTabs()
        addAboutTab()
    }
    
    private func addSettingsTab() {
        let settingsVC = NSHostingController(rootView: SettingsView(settings: settings, updater: updater))
        settingsVC.title = "Settings"
        
        let settingsTab = NSTabViewItem(viewController: settingsVC)
        settingsTab.label = "Settings"
        settingsTab.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: "Settings")
        addTabViewItem(settingsTab)
    }
    
    private func addDestinationTabs() {
        for case let destination as any ConfigurableDestination in destinations.destinations {
            let tab = destination.settingsTab
            tab.content.title = tab.title
            let item = NSTabViewItem(viewController: tab.content)
            item.label = tab.label
            item.image = tab.image
            addTabViewItem(item)
        }
    }
    
    private func addAboutTab() {
        let aboutVC = NSHostingController(rootView: AboutView())
        aboutVC.title = "About"
        let aboutTab = NSTabViewItem(viewController: aboutVC)
        aboutTab.label = "About"
        aboutTab.image = NSImage(systemSymbolName: "info.circle", accessibilityDescription: "About")
        addTabViewItem(aboutTab)
    }
}
