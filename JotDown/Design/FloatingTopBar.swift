//
//  FloatingTopBar.swift
//  JotDown
//

import SwiftUI

/// A bar that floats over its content. What scrolls beneath it is blurred, fully behind the bar
/// and fading out gradually below it.
struct FloatingTopBar<Bar: View, Content: View>: View {
    /// How far the frost reaches below the bar, so its fade has room to be gradual
    static var fade: CGFloat { 28 }

    /// How much of the tint covers the material. The material alone has a grey of its own, which would
    /// show as a band against a solid background; most of it is covered, a little blur is left
    static var tintOpacity: Double { 0.8 }

    private let bar: Bar
    private let tint: Color
    private let content: (CGFloat) -> Content
    @State private var barHeight: CGFloat = 52

    /// `content` receives the height of the whole frost (bar and fade), to keep its first row clear of it
    /// `tint` is the colour behind the content when it is solid, so the frost matches it; clear keeps the plain material
    init(tint: Color = .clear, @ViewBuilder bar: () -> Bar, @ViewBuilder content: @escaping (_ frostHeight: CGFloat) -> Content) {
        self.tint = tint
        self.bar = bar()
        self.content = content
    }

    var body: some View {
        ZStack(alignment: .top) {
            content(barHeight + Self.fade)
            Rectangle()
                .fill(.regularMaterial)
                .overlay(tint.opacity(Self.tintOpacity))
                .frame(height: barHeight + Self.fade)
                .mask(LinearGradient(stops: Self.frostStops(), startPoint: .top, endPoint: .bottom))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            bar
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(key: BarHeightKey.self, value: proxy.size.height)
                    }
                )
        }
        .onPreferenceChange(BarHeightKey.self) { barHeight = $0 }
    }

    /// How far scrolling content is inset so that its first line starts where the frost ends.
    /// `textInset` is space the content already leaves above its first line
    static func contentInset(frostHeight: CGFloat, textInset: CGFloat) -> CGFloat {
        max(0, frostHeight - textInset)
    }

    /// Fully frosted down to `fadeStart` of the frost's height, then smoothstep-eased to nothing,
    /// so the fade has no visible start or end
    static func frostStops(fadeStart: Double = 0.35, steps: Int = 10) -> [Gradient.Stop] {
        [Gradient.Stop(color: .black, location: 0)] + (0...steps).map { i in
            let t = Double(i) / Double(steps)
            let eased = t * t * (3 - 2 * t)
            return Gradient.Stop(color: .black.opacity(1 - eased), location: fadeStart + (1 - fadeStart) * t)
        }
    }
}

private struct BarHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}
