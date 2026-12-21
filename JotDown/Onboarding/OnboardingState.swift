//
//  OnboardingState.swift
//  JotDown
//

import Foundation

/// Remembers whether the welcome window has been shown
struct OnboardingState {
    /// Preferences which only an existing user has
    private static let existingUserKeys = [
        AppConstants.Keys.fontSize,
        AppConstants.Keys.quickPadDraft,
        AppConstants.Keys.monospaced,
        AppConstants.Keys.windowTranslucent,
        AppConstants.Keys.popupTranslucent,
        AppConstants.Keys.shortcutVerified,
        AppConstants.Keys.defaultDestination
    ]

    let defaults: UserDefaults
    var isTesting = AppEnvironment.isTesting || AppEnvironment.isUITesting

    var isCompleted: Bool {
        get { defaults.bool(forKey: AppConstants.Keys.onboardingCompleted) }
        nonmutating set { defaults.set(newValue, forKey: AppConstants.Keys.onboardingCompleted) }
    }

    /// People who used JotDown before the welcome window existed are not welcomed
    func shouldShow() -> Bool {
        guard !isTesting, !isCompleted else { return false }
        // The welcome itself writes some of these keys, so they say nothing once it has started
        if !defaults.bool(forKey: AppConstants.Keys.onboardingStarted) {
            if Self.existingUserKeys.contains(where: { defaults.object(forKey: $0) != nil }) {
                isCompleted = true
                return false
            }
            defaults.set(true, forKey: AppConstants.Keys.onboardingStarted)
        }
        return true
    }
}
