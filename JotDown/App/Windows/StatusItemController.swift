//
//  StatusItemController.swift
//  JotDown
//

import AppKit

/// The menu bar item and the popover it shows
@MainActor
final class StatusItemController: NSObject, NSPopoverDelegate {
    let statusItem: NSStatusItem
    let popover: NSPopover
    private var dismisser: PopoverDismisser?

    init(content: NSViewController) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        popover = NSPopover()
        super.init()

        popover.contentSize = NSSize(width: AppConstants.width, height: AppConstants.height)
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        popover.contentViewController = content

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "note.text", accessibilityDescription: AppConstants.appName)
            button.action = #selector(togglePopover)
            button.target = self
        }
        statusItem.isVisible = true
    }

    @objc func togglePopover() {
        if popover.isShown {
            closePopover()
        } else {
            showPopover()
        }
    }

    /// Does nothing when the popover is already open
    func showPopover() {
        guard !popover.isShown, let button = statusItem.button else { return }
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        NSApp.activate(ignoringOtherApps: true)
    }

    func closePopover() {
        popover.performClose(nil)
    }
}

// MARK: - Dismissing
extension StatusItemController {
    /// A transient popover stops closing by itself once a menu was opened from it,
    /// so it also closes when another app is clicked or becomes active
    func popoverDidShow(_ notification: Notification) {
        dismisser = PopoverDismisser { [weak self] in self?.popover.close() }
        dismisser?.start()
    }

    func popoverDidClose(_ notification: Notification) {
        dismisser?.stop()
        dismisser = nil
    }
}
