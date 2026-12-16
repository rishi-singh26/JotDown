//
//  ShortcutVerifier.swift
//  JotDown
//

import Foundation

/// Checks that the shortcut can be run, which creates a test note
@MainActor
final class ShortcutVerifier: ObservableObject {
    static let testNote = "JotDown shortcut verification note"

    @Published private(set) var isVerifying = false
    @Published var showError = false

    private let destination: AppleNotesDestination

    init(destination: AppleNotesDestination) {
        self.destination = destination
    }

    func verify() async {
        guard !isVerifying else { return }
        isVerifying = true
        defer { isVerifying = false }

        do {
            try await destination.runShortcut(with: Self.testNote)
            destination.settings.isShortcutVerified = true
        } catch {
            print("Shortcut verification failed: \(error)")
            destination.settings.isShortcutVerified = false
            showError = true
        }
    }
}
