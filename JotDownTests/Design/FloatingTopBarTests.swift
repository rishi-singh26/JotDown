import XCTest
import SwiftUI
@testable import JotDown

final class FloatingTopBarTests: XCTestCase {
    private func opacity(_ stop: Gradient.Stop) -> Double {
        Double(NSColor(stop.color).usingColorSpace(.sRGB)?.alphaComponent ?? -1)
    }

    func testIsFullyFrostedAtTheTopAndClearAtTheBottom() {
        let stops = FloatingTopBar<EmptyView, EmptyView>.frostStops()
        XCTAssertEqual(stops.first?.location, 0)
        XCTAssertEqual(opacity(stops.first!), 1, accuracy: 0.001)
        XCTAssertEqual(stops.last?.location ?? 0, 1, accuracy: 0.0001)
        XCTAssertEqual(opacity(stops.last!), 0, accuracy: 0.001)
    }

    func testStaysFullyFrostedUntilTheFadeStarts() {
        let stops = FloatingTopBar<EmptyView, EmptyView>.frostStops(fadeStart: 0.35)
        // The first eased stop sits where the fade begins and is still full strength
        XCTAssertEqual(stops[1].location, 0.35, accuracy: 0.0001)
        XCTAssertEqual(opacity(stops[1]), 1, accuracy: 0.001)
    }

    func testLocationsNeverDecreaseAndOpacityNeverRises() {
        let stops = FloatingTopBar<EmptyView, EmptyView>.frostStops(fadeStart: 0.35, steps: 10)
        for (a, b) in zip(stops, stops.dropFirst()) {
            XCTAssertLessThanOrEqual(a.location, b.location)
            XCTAssertGreaterThanOrEqual(opacity(a) + 0.001, opacity(b))
        }
    }

    func testFadeIsEasedNotLinear() {
        let stops = FloatingTopBar<EmptyView, EmptyView>.frostStops(fadeStart: 0, steps: 10)
        // Halfway through the fade smoothstep is exactly one half
        XCTAssertEqual(opacity(stops[6]), 0.5, accuracy: 0.01)
        // Near the ends it moves more slowly than a straight line would
        XCTAssertGreaterThan(opacity(stops[2]), 0.9)
        XCTAssertLessThan(opacity(stops[10]), 0.1)
    }

    func testContentStartsWhereTheFrostEnds() {
        // The first line sits `textInset` below the scroll inset, so the two add up to the frost height
        XCTAssertEqual(FloatingTopBar<EmptyView, EmptyView>.contentInset(frostHeight: 80, textInset: 10), 70)
        XCTAssertEqual(FloatingTopBar<EmptyView, EmptyView>.contentInset(frostHeight: 5, textInset: 10), 0)
    }
}

extension FloatingTopBarTests {
    /// Covering the material completely would remove the blur; covering too little leaves its grey visible
    func testTheTintCoversMostOfTheMaterialButNotAllOfIt() {
        XCTAssertGreaterThan(FloatingTopBar<EmptyView, EmptyView>.tintOpacity, 0.5)
        XCTAssertLessThan(FloatingTopBar<EmptyView, EmptyView>.tintOpacity, 1)
    }
}
