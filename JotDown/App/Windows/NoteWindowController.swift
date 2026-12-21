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
    private var trafficLightObservers: [NSObjectProtocol] = []
    private var observedViews: [ObjectIdentifier] = []

    /// The size of a traffic light and the space between two of them
    private static let trafficLightSize: CGFloat = 14
    private static let trafficLightGap: CGFloat = 9

    init(content: NSViewController, pin: PinState, onClose: @escaping @MainActor () -> Void) {
        self.pin = pin
        self.onClose = onClose

        let window = NSWindow(contentViewController: content)
        window.title = AppConstants.appName
        content.view.setAccessibilityLabel(AccessibilityText.windowLabel)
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
        alignTrafficLights()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Centres the traffic lights on the buttons of the top bar, as far from the left edge as from
    /// the top. The system keeps them in a title bar of its own height, so that bar is made as tall
    /// as the lights need and the buttons are placed in it
    func alignTrafficLights() {
        guard let window, !window.styleMask.contains(.fullScreen),
              let titlebar = window.standardWindowButton(.closeButton)?.superview,
              let container = titlebar.superview, let frameView = container.superview else { return }
        let center = QuickPadView.windowBarCenter
        let height = center * 2
        let frame = NSRect(x: 0, y: frameView.bounds.height - height, width: frameView.bounds.width, height: height)
        if container.frame != frame {
            container.frame = frame
            titlebar.frame = container.bounds
        }
        var x = center - Self.trafficLightSize / 2
        for type in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            guard let button = window.standardWindowButton(type) else { continue }
            let origin = NSPoint(x: x, y: height - center - button.frame.height / 2)
            if button.frame.origin != origin { button.setFrameOrigin(origin) }
            x += button.frame.width + Self.trafficLightGap
        }
        keepTrafficLightsAligned()
    }

    /// AppKit puts the lights and their title bar back whenever it lays them out again, for example
    /// while leaving full screen. Moving them as it happens, instead of when it is over, keeps them
    /// from jumping. The views can be replaced, so what is watched is checked on every alignment
    private func keepTrafficLightsAligned() {
        guard let window, let close = window.standardWindowButton(.closeButton),
              let titlebar = close.superview, let container = titlebar.superview else { return }
        var views: [NSView] = [titlebar, container]
        views += [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton].compactMap { window.standardWindowButton($0) }
        let ids = views.map(ObjectIdentifier.init)
        guard ids != observedViews else { return }

        trafficLightObservers.forEach(NotificationCenter.default.removeObserver)
        observedViews = ids
        trafficLightObservers = views.map { view in
            view.postsFrameChangedNotifications = true
            return NotificationCenter.default.addObserver(forName: NSView.frameDidChangeNotification, object: view, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.alignTrafficLights() }
            }
        }
    }

    func windowDidResize(_ notification: Notification) {
        alignTrafficLights()
    }

    func windowDidBecomeKey(_ notification: Notification) {
        alignTrafficLights()
    }

    func windowDidExitFullScreen(_ notification: Notification) {
        alignTrafficLights()
    }

    func togglePinToTop() {
        pin.isPinned.toggle()
        window?.level = pin.isPinned ? .floating : .normal
    }

    func windowWillClose(_ notification: Notification) {
        trafficLightObservers.forEach(NotificationCenter.default.removeObserver)
        trafficLightObservers = []
        observedViews = []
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
