//
//  Glass.swift
//  JotDown
//

import SwiftUI

/// Liquid Glass on macOS 26, a material look before it
private struct GlassBackground<S: InsettableShape>: ViewModifier {
    let shape: S
    var interactive = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var forcesFallback: Bool {
        #if DEBUG
        ProcessInfo.processInfo.environment["JOTDOWN_FORCE_GLASS_FALLBACK"] != nil
        #else
        false
        #endif
    }

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(shape.fill(Theme.controlFill)).overlay(shape.strokeBorder(Theme.separator))
        } else {
            #if compiler(>=6.2)
            if #available(macOS 26, *), !forcesFallback {
                content.glassEffect(Self.style(interactive: interactive), in: shape)
            } else {
                fallback(content)
            }
            #else
            fallback(content)
            #endif
        }
    }

    #if compiler(>=6.2)
    @available(macOS 26, *)
    private static func style(interactive: Bool) -> Glass {
        interactive ? Glass.regular.interactive() : Glass.regular
    }
    #endif

    private func fallback(_ content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: shape)
            .overlay(shape.strokeBorder(.white.opacity(0.35), lineWidth: 1))
            .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
    }
}

extension View {
    func glassCapsule(interactive: Bool = false) -> some View {
        modifier(GlassBackground(shape: Capsule(), interactive: interactive))
    }

    func glassCard(cornerRadius: CGFloat) -> some View {
        modifier(GlassBackground(shape: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)))
    }
}

extension View {
    /// The system's prominent glass button on macOS 26, a prominent bordered button before it
    @ViewBuilder
    func prominentGlassButtonStyle() -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            buttonStyle(.glassProminent)
        } else {
            buttonStyle(.borderedProminent)
        }
        #else
        buttonStyle(.borderedProminent)
        #endif
    }

    /// The system's glass button on macOS 26, a bordered button before it
    @ViewBuilder
    func glassButtonStyle() -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            buttonStyle(.glass)
        } else {
            buttonStyle(.bordered)
        }
        #else
        buttonStyle(.bordered)
        #endif
    }
}

enum GlassSupport {
    /// Whether real Liquid Glass can be drawn
    static var isAvailable: Bool {
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            #if DEBUG
            return ProcessInfo.processInfo.environment["JOTDOWN_FORCE_GLASS_FALLBACK"] == nil
            #else
            return true
            #endif
        }
        #endif
        return false
    }
}
