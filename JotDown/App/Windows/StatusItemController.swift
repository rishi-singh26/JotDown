//
//  StatusItemController.swift
//  JotDown
//

import AppKit

/// The menu bar item and the popover it shows
@MainActor
final class StatusItemController: NSObject {
    let statusItem: NSStatusItem
    let popover: NSPopover

    init(content: NSViewController) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        popover = NSPopover()
        super.init()

        popover.contentSize = NSSize(width: AppConstants.width, height: AppConstants.height)
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = content

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "note.text", accessibilityDescription: AppConstants.appName)
            button.action = #selector(togglePopover)
            button.target = self
        }
        statusItem.isVisible = true
    }

    @objc func togglePopover() {
        guard let button = statusItem.button else { return }

        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
