//
//  NoteWindowController.swift
//  JotDown
//

import AppKit

/// The translucent editor window
@MainActor
final class NoteWindowController: NSWindowController, NSWindowDelegate {
    let pin: PinState
    var isPinnedToTop: Bool { pin.isPinned }

    private let onClose: @MainActor () -> Void

    init(content: NSViewController, pin: PinState, onClose: @escaping @MainActor () -> Void) {
        self.pin = pin
        self.onClose = onClose

        let window = NSWindow(contentViewController: content)
        window.title = AppConstants.appName
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.minSize = NSSize(width: AppConstants.width, height: AppConstants.height)
        window.isReleasedWhenClosed = false
        Self.makeTranslucent(window, content: content.view)

        // Restore the saved size and position, or fall back to the default
        window.setContentSize(NSSize(width: AppConstants.width, height: AppConstants.height))
        window.center()
        window.setFrameUsingName(AppEnvironment.windowAutosaveName)
        window.setFrameAutosaveName(AppEnvironment.windowAutosaveName)

        super.init(window: window)

        shouldCascadeWindows = false
        window.delegate = self
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func togglePinToTop() {
        pin.isPinned.toggle()
        window?.level = pin.isPinned ? .floating : .normal
    }

    func windowWillClose(_ notification: Notification) {
        window?.saveFrame(usingName: AppEnvironment.windowAutosaveName)
        window?.setFrameAutosaveName("") // free the name for the next window
        onClose()
    }

    /// Puts the content in a visual effect view with a thin border
    private static func makeTranslucent(_ window: NSWindow, content: NSView) {
        window.isOpaque = false
        window.backgroundColor = .clear

        let visualEffectView = NSVisualEffectView()
        visualEffectView.blendingMode = .behindWindow
        visualEffectView.material = .sidebar
        visualEffectView.state = .active

        // Border around the window, which has no title bar. macOS 26 draws its own rounded window
        if #unavailable(macOS 26) {
            visualEffectView.wantsLayer = true
            visualEffectView.layer?.borderWidth = 1
            visualEffectView.layer?.borderColor = NSColor.gray.withAlphaComponent(0.5).cgColor
            visualEffectView.layer?.cornerRadius = 12
        }

        visualEffectView.translatesAutoresizingMaskIntoConstraints = false
        visualEffectView.addSubview(content)
        content.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: visualEffectView.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: visualEffectView.trailingAnchor),
            content.topAnchor.constraint(equalTo: visualEffectView.topAnchor),
            content.bottomAnchor.constraint(equalTo: visualEffectView.bottomAnchor)
        ])

        window.contentView = visualEffectView
    }
}
