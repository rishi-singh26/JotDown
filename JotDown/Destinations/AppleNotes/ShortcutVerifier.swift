//
//  ShortcutVerifier.swift
//  JotDown
//

import Foundation

/// Checks that the shortcut can be run, which creates a test note
@MainActor
final class ShortcutVerifier: ObservableObject {
    static let testNote = "JotDown shortcut verification note"

    /// Why the last verification did not work
    enum Failure: Equatable { case permission, notFound, timedOut, other }

    @Published private(set) var isVerifying = false
    @Published var showError = false
    @Published private(set) var failure: Failure?

    private let destination: AppleNotesDestination

    init(destination: AppleNotesDestination) {
        self.destination = destination
    }

    func verify() async {
        guard !isVerifying else { return }
        isVerifying = true
        failure = nil
        defer { isVerifying = false }

        do {
            try await destination.runShortcut(with: Self.testNote)
            destination.settings.isShortcutVerified = true
            // It ran, so it is allowed
            destination.settings.record(.allowed, for: .shortcutsEvents)
        } catch {
            print("Shortcut verification failed: \(error)")
            failure = Self.failure(for: error)
            if failure == .permission { destination.settings.record(.denied, for: .shortcutsEvents) }
            destination.settings.isShortcutVerified = false
            showError = true
        }
    }

    private static func failure(for error: any Error) -> Failure {
        switch error as? ScriptError {
        case .permissionDenied: .permission
        case .shortcutNotFound: .notFound
        case .timedOut: .timedOut
        case .failed, nil: .other
        }
    }
}
