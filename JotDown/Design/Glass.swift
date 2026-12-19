//
//  Glass.swift
//  JotDown
//

import SwiftUI

/// Liquid Glass on macOS 26, a material look before it
private struct GlassBackground<S: InsettableShape>: ViewModifier {
    let shape: S
    var interactive = false
    /// Colours the glass. Without glass the caller keeps its own solid fill
    var tint: Color?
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
            content.background(shape.fill(tint ?? Theme.controlFill)).overlay(shape.strokeBorder(Theme.separator))
        } else {
            #if compiler(>=6.2)
            if #available(macOS 26, *), !forcesFallback {
                content.glassEffect(Self.style(interactive: interactive, tint: tint), in: shape)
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
    private static func style(interactive: Bool, tint: Color?) -> Glass {
        var glass = Glass.regular
        if let tint { glass = glass.tint(tint) }
        return interactive ? glass.interactive() : glass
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

    /// A tinted glass capsule on macOS 26; `fallback` is drawn behind the view on older systems
    @ViewBuilder
    func tintedGlassCapsule<F: View>(_ tint: Color, fallback: () -> F) -> some View {
        if GlassSupport.isAvailable {
            modifier(GlassBackground(shape: Capsule(), interactive: true, tint: tint))
        } else {
            background(fallback())
        }
    }

    func glassCard(cornerRadius: CGFloat) -> some View {
        modifier(GlassBackground(shape: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)))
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
