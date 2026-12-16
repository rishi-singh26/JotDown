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

    private let controller: AppController
    private let scripts: AppleScriptManager

    init(controller: AppController? = nil, scripts: AppleScriptManager = AppleScriptManager()) {
        self.controller = controller ?? .shared
        self.scripts = scripts
    }

    func verify() async {
        guard !isVerifying else { return }
        isVerifying = true
        defer { isVerifying = false }

        do {
            try await scripts.runShortcut(with: Self.testNote)
            controller.isShortcutVerified = true
        } catch {
            print("Shortcut verification failed: \(error)")
            controller.isShortcutVerified = false
            showError = true
        }
    }
}
