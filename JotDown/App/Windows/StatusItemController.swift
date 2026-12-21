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
    /// The size the user chose, asked for each time the popover opens
    private let chosenSize: () -> CGSize
    private let onShow: () -> Void

    init(
        content: NSViewController,
        size: @escaping () -> CGSize = { PopupSize.standard.size },
        onShow: @escaping () -> Void = {}
    ) {
        chosenSize = size
        self.onShow = onShow
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        popover = NSPopover()
        super.init()

        popover.contentSize = chosenSize()
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        popover.contentViewController = content
        content.view.setAccessibilityLabel(AccessibilityText.popupOpened)

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "note.text", accessibilityDescription: AppConstants.appName)
            button.setAccessibilityLabel(AccessibilityText.statusItemLabel)
            button.setAccessibilityHelp(AccessibilityText.statusItemHelp)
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
        applySize()
        NoteNSTextView.prepareEditor(in: popover.contentViewController?.view)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Sets the size the popover opens with: the chosen one, made smaller when the screen cannot hold it.
    /// `visibleFrame` is the room there is; it defaults to that of the screen holding the menu bar item
    func applySize(visibleFrame: CGRect? = nil) {
        let room = visibleFrame ?? (statusItem.button?.window?.screen ?? NSScreen.main)?.visibleFrame
        popover.contentSize = room.map { PopupSize.fitted(chosenSize(), in: $0) } ?? chosenSize()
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
        NoteNSTextView.focusEditor(in: popover.contentViewController?.view.window)
        onShow()
    }

    func popoverDidClose(_ notification: Notification) {
        dismisser?.stop()
        dismisser = nil
    }
}
