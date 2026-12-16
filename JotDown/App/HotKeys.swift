//
//  HotKeys.swift
//  JotDown
//
//  Created by Rishi Singh on 20/06/25.
//

import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    static let toggleMenuBarPopup = Self("toggleMenuBarPopup", default: .init(.j, modifiers: [.command, .shift]))
    static let toggleJotDownWindow = Self("toggleJotDownWindow", default: .init(.j, modifiers: [.command, .option]))
}

/// The system wide shortcuts, which work while other apps are active
@MainActor
enum HotKeys {
    static func register(togglePopover: @escaping @MainActor () -> Void, openWindow: @escaping @MainActor () -> Void) {
        KeyboardShortcuts.onKeyUp(for: .toggleMenuBarPopup) { togglePopover() }
        KeyboardShortcuts.onKeyUp(for: .toggleJotDownWindow) { openWindow() }
    }
}
