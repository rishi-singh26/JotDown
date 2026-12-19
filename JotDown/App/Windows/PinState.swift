//
//  PinState.swift
//  JotDown
//

import Foundation

/// Whether the window floats above others, shared by the window and its views
@MainActor
final class PinState: ObservableObject {
    @Published var isPinned = false
}
