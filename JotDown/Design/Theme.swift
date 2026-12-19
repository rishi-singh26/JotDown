//
//  Theme.swift
//  JotDown
//

import SwiftUI
import AppKit

extension Color {
    /// A colour which follows the appearance
    init(light: NSColor, dark: NSColor) {
        self = Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        })
    }

    init(hex: UInt32, alpha: Double = 1) {
        self = Color(nsColor: NSColor(hex: hex, alpha: alpha))
    }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: Double = 1) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}

/// Colours of the Tahoe design
enum Theme {
    static let yellow = Color(hex: 0xFFCC00)
    static let onYellow = Color(hex: 0x2B2100)
    static let onYellowTile = Color(hex: 0x5A4300)

    static let caret = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(hex: 0xFFD60A) : NSColor(hex: 0xE0B000)
    }

    static let secondaryText = Color(light: NSColor(hex: 0x6B6B70), dark: NSColor(hex: 0xA1A1A8))
    static let placeholder = Color(light: NSColor(hex: 0x76767B), dark: NSColor(hex: 0x8E8E93))

    // Status colours, all at least 4.5:1 on their background
    static let statusBlue = Color(light: NSColor(hex: 0x0063CC), dark: NSColor(hex: 0x64A8FF))
    static let statusGreen = Color(light: NSColor(hex: 0x1C7C33), dark: NSColor(hex: 0x5AD178))
    static let statusOrange = Color(light: NSColor(hex: 0xA64B00), dark: NSColor(hex: 0xFFAA4D))
    static let statusRed = Color(light: NSColor(hex: 0xC2261D), dark: NSColor(hex: 0xFF8A80))

    static let groupFill = Color(light: NSColor(white: 0, alpha: 0.035), dark: NSColor(white: 1, alpha: 0.05))
    static let separator = Color(light: NSColor(white: 0, alpha: 0.07), dark: NSColor(white: 1, alpha: 0.08))
    static let controlFill = Color(light: NSColor.white, dark: NSColor(white: 1, alpha: 0.14))
    static let windowSolid = Color(light: NSColor.white, dark: NSColor(hex: 0x1E1E21))
}
