//
//  QuickPadView.swift
//  JotDown
//
//  Created by Rishi Singh on 19/06/25.
//

import SwiftUI
import KeyboardShortcuts

/// What the editor's buttons and menu can ask the app to do
struct EditorActions {
    var openWindow: () -> Void = {}
    var showPopup: () -> Void = {}
    var togglePin: () -> Void = {}
    var openSettings: () -> Void = {}
    var openAbout: () -> Void = {}
    var openWelcome: () -> Void = {}
    var checkForUpdates: () -> Void = {}
    var quit: () -> Void = {}
}

private typealias EditorMenuText = AccessibilityText.EditorMenu

struct QuickPadView: View {
    @ObservedObject var settings: SettingsStore
    @ObservedObject var model: NoteEditorModel
    @ObservedObject var pin: PinState

    let actions: EditorActions
    var isWindow: Bool

    /// Room for the traffic lights, which are as far from the left edge as from the top
    private static let trafficLightsWidth: CGFloat = 88
    private static let windowTopPadding: CGFloat = 10
    /// The buttons in the bar are 32 pt high; the window's traffic lights are centred on the same line
    static let windowBarCenter: CGFloat = windowTopPadding + 16

    @MainActor
    init(
        settings: SettingsStore,
        model: NoteEditorModel,
        pin: PinState? = nil,
        actions: EditorActions = EditorActions(),
        isWindow: Bool = false
    ) {
        self.settings = settings
        self.model = model
        self.pin = pin ?? PinState()
        self.actions = actions
        self.isWindow = isWindow
    }

    private var background: Color {
        let translucent = isWindow ? settings.isWindowTranslucent : settings.isPopupTranslucent
        return translucent ? .clear : Color(NSColor.textBackgroundColor)
    }

    private var isNoteEmpty: Bool {
        NoteEditorModel.isBlank(settings.noteText)
    }

    private var sendPhase: SendButton.Phase {
        if model.isSaving { return .sending }
        if case .saved = model.status { return .sent }
        return .idle
    }

    private var placeholder: String {
        if case .saved = model.status { return "Sent. What's next?" }
        return "Jot something down…"
    }

    var body: some View {
        FloatingTopBar(tint: background) {
            topBar
        } content: { frostHeight in
            VStack(spacing: 0) {
                editor(topInset: FloatingTopBar<EmptyView, EmptyView>.contentInset(
                    frostHeight: frostHeight, textInset: NoteTextView.inset.height
                ))
                if let banner = model.banner {
                    EditorBannerView(banner: banner)
                        .padding(.horizontal, 10)
                        .padding(.bottom, 10)
                        .transition(.opacity)
                }
                StatusBar(status: model.status, text: settings.noteText, horizontalPadding: isWindow ? 20 : 16)
            }
        }
        .background(background)
        .animation(.easeOut(duration: 0.15), value: model.banner?.id)
        .onChange(of: model.banner?.id) { old, new in
            // The banner's button had the VoiceOver cursor; without a new home it is lost
            if old != nil, new == nil { NoteNSTextView.focusEditor(in: NSApp.keyWindow) }
        }
        .frame(minWidth: CGFloat(AppConstants.minWidth), minHeight: CGFloat(AppConstants.minHeight))
        .ignoresSafeArea(.container, edges: isWindow ? .top : [])
    }

    // MARK: - Top bar
    private var topBar: some View {
        HStack(spacing: 8) {
            if isWindow { Color.clear.frame(width: Self.trafficLightsWidth, height: 1) }
            if settings.showsDestination(inWindow: isWindow) { destinationMenu }
            Spacer(minLength: 8)
            HStack(spacing: 0) {
                if isWindow {
                    IconPillButton(systemImage: pin.isPinned ? "pin.fill" : "pin", label: "Keep window on top", isOn: pin.isPinned, action: actions.togglePin)
                } else {
                    IconPillButton(systemImage: "arrow.up.left.and.arrow.down.right", label: "Open in window", action: actions.openWindow)
                }
                moreMenu
            }
            .padding(1)
            .glassCapsule(interactive: true)
            SendButton(phase: sendPhase, isEnabled: !isNoteEmpty && !model.isSaving) {
                // Text still being composed (input method) belongs to the note
                NSApp.sendAction(#selector(NoteNSTextView.commitComposition), to: nil, from: nil)
                Task { await model.save() }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, isWindow ? Self.windowTopPadding : 12)
        .padding(.bottom, 8)
    }

    /// How notes are sent, or where in the destination they go when there is no choice of method
    private var pillDetail: String? {
        if let method = model.currentMethodTitle { return method }
        guard !model.destinationLocation.isEmpty, model.destinationLocation != model.destinationName else { return nil }
        return model.destinationLocation.components(separatedBy: " › ").last
    }

    private var destinationMenu: some View {
        Menu {
            if model.destinationOptions.count > 1 || model.saveMethods.isEmpty {
                ForEach(model.destinationOptions, id: \.id) { destination in
                    Toggle(destination.displayLocation, isOn: Binding(
                        get: { destination.id == model.destinationID },
                        set: { _ in model.selectDestination(id: destination.id) }
                    ))
                }
            }
            if !model.saveMethods.isEmpty {
                Section("Send with") {
                    ForEach(model.saveMethods) { method in
                        Toggle(method.title, isOn: Binding(
                            get: { method.id == model.currentSaveMethodID },
                            // A method which cannot be used yet opens the settings and the choice stays
                            set: { _ in model.selectSaveMethod(id: method.id) }
                        ))
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                AppTile(systemImage: model.destinationSymbol, size: 20)
                // Text(model.destinationName)
                if let detail = pillDetail {
                    // Text("›").foregroundStyle(Theme.secondaryText)
                    Text(detail)
                        // .foregroundStyle(Theme.secondaryText)
                }
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Theme.secondaryText)
            }
            .font(.system(size: 13, weight: .medium))
            .lineLimit(1)
            // .padding(.leading, 6)
            // .padding(.trailing, 9)
            .padding(.horizontal, 9)
            .frame(height: 32)
            .glassCapsule(interactive: true)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("Destination")
        .accessibilityValue(AccessibilityText.destinationValue(location: model.destinationLocation, method: model.currentMethodTitle))
    }

    /// The keys belong to the main menu, which also works while a window has focus. Registering them
    /// here too could run an action twice, so they are only shown
    private var moreMenu: some View {
        Menu {
            if isWindow {
                Toggle(EditorMenuText.keepOnTop, isOn: Binding(get: { pin.isPinned }, set: { _ in actions.togglePin() }))
                    .accessibilityHint(AccessibilityText.shortcutHint(EditorMenuText.keepOnTopKeys))
                Button(EditorMenuText.showPopup, action: actions.showPopup)
                Divider()
            }
            Button(EditorMenuText.copyNote, action: model.copyNote)
                .accessibilityHint(AccessibilityText.shortcutHint(EditorMenuText.copyNoteKeys))
                .disabled(isNoteEmpty)
            Button(EditorMenuText.clearDraft, action: model.requestClearDraft)
                .accessibilityHint(AccessibilityText.shortcutHint(EditorMenuText.clearDraftKeys))
                .disabled(isNoteEmpty || model.isSaving)
            Divider()
            Button(EditorMenuText.settings, action: actions.openSettings)
                .accessibilityHint(AccessibilityText.shortcutHint(EditorMenuText.settingsKeys))
            Button("About \(AppConstants.appName)", action: actions.openAbout)
            Button(EditorMenuText.welcomeGuide, action: actions.openWelcome)
            Button(EditorMenuText.checkForUpdates, action: actions.checkForUpdates)
            Divider()
            Button("Quit \(AppConstants.appName)", action: actions.quit)
                .accessibilityHint(AccessibilityText.shortcutHint(EditorMenuText.quitKeys))
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 14, weight: .bold))
                .frame(width: 30, height: 30)
                .contentShape(Circle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel(EditorMenuText.more)
    }

    // MARK: - Editor
    private func editor(topInset: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            NoteTextView(text: $settings.noteText, fontSize: settings.fontSize, monospaced: settings.monospaced, topInset: topInset, placeholder: placeholder, draftGeneration: { [model] in model.draftGeneration })
            if settings.noteText.isEmpty {
                Text(placeholder)
                    .font(.system(size: settings.fontSize))
                    .foregroundStyle(Theme.placeholder)
                    .padding(.leading, NoteTextView.inset.width + NoteTextView.linePadding)
                    .padding(.top, NoteTextView.inset.height + topInset)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: settings.noteText) { _, newValue in
            model.textDidChange(to: newValue)
        }
    }
}
