#if DEBUG
import XCTest
@testable import JotDown

@MainActor
final class DeveloperResetTests: XCTestCase {
    private var store: TestStore!
    private var reset: DeveloperReset!
    private let frameKey = "NSWindow Frame JotDownWindowForTests"

    private var defaults: UserDefaults { store.defaults }

    override func setUp() async throws {
        store = TestStore()
        reset = DeveloperReset(defaults: store.defaults)
        reset.windowFrameKey = frameKey
        fillEverything()
    }

    override func tearDown() async throws {
        store.remove()
    }

    /// A user who has used everything: every key has a value
    private func fillEverything() {
        defaults.set(true, forKey: AppConstants.Keys.onboardingCompleted)
        defaults.set(true, forKey: AppConstants.Keys.onboardingStarted)
        defaults.set(true, forKey: AppConstants.Keys.shortcutVerified)
        defaults.set(true, forKey: AppConstants.Keys.useShortcutToSave)
        defaults.set("allowed", forKey: AppConstants.Keys.notesPermission)
        defaults.set("denied", forKey: AppConstants.Keys.shortcutsPermission)
        defaults.set("appleNotes", forKey: AppConstants.Keys.defaultDestination)
        defaults.set("a draft", forKey: AppConstants.Keys.quickPadDraft)
        defaults.set(true, forKey: AppConstants.Keys.monospaced)
        defaults.set(21.0, forKey: AppConstants.Keys.fontSize)
        defaults.set(true, forKey: AppConstants.Keys.windowTranslucent)
        defaults.set(true, forKey: AppConstants.Keys.popupTranslucent)
        defaults.set(false, forKey: AppConstants.Keys.showsDestinationInPopup)
        defaults.set(false, forKey: AppConstants.Keys.showsDestinationInWindow)
        defaults.set("wide", forKey: AppConstants.Keys.popupWidth)
        defaults.set("tall", forKey: AppConstants.Keys.popupHeight)
        defaults.set("0 0 600 450", forKey: frameKey)
        defaults.set("unrelated", forKey: "someOtherKey")
    }

    private func isSet(_ key: String) -> Bool { defaults.object(forKey: key) != nil }

    private var flagKeys: [String] { DeveloperReset.Flag.allCases.flatMap(\.keys) }

    // MARK: - One flag at a time
    func testResettingTheWelcomeFlagClearsOnlyThat() {
        reset.reset(.welcome)

        XCTAssertFalse(isSet(AppConstants.Keys.onboardingCompleted))
        XCTAssertFalse(isSet(AppConstants.Keys.onboardingStarted))
        for key in flagKeys where !DeveloperReset.Flag.welcome.keys.contains(key) { XCTAssertTrue(isSet(key), key) }
    }

    func testResettingTheShortcutClearsVerificationAndMethod() {
        reset.reset(.shortcut)

        XCTAssertFalse(isSet(AppConstants.Keys.shortcutVerified))
        XCTAssertFalse(isSet(AppConstants.Keys.useShortcutToSave))
        XCTAssertTrue(isSet(AppConstants.Keys.notesPermission))
        XCTAssertTrue(isSet(AppConstants.Keys.onboardingCompleted))
    }

    func testResettingPermissionsClearsBothRememberedAnswers() {
        reset.reset(.permissions)

        XCTAssertFalse(isSet(AppConstants.Keys.notesPermission))
        XCTAssertFalse(isSet(AppConstants.Keys.shortcutsPermission))
        XCTAssertTrue(isSet(AppConstants.Keys.shortcutVerified))
    }

    func testResettingTheDestinationClearsTheChoice() {
        reset.reset(.destination)

        XCTAssertFalse(isSet(AppConstants.Keys.defaultDestination))
        XCTAssertTrue(isSet(AppConstants.Keys.onboardingCompleted))
    }

    func testEveryFlagOwnsItsOwnKeys() {
        XCTAssertEqual(flagKeys.count, Set(flagKeys).count, "A key belongs to one flag only")
        XCTAssertTrue(Set(flagKeys).isDisjoint(with: DeveloperReset.preferenceKeys))
        for flag in DeveloperReset.Flag.allCases { XCTAssertFalse(flag.keys.isEmpty) }
    }

    func testEveryStoredFlagIsCovered() {
        let covered = Set(flagKeys + DeveloperReset.preferenceKeys)
        let all: [String] = [
            AppConstants.Keys.quickPadDraft, AppConstants.Keys.monospaced, AppConstants.Keys.fontSize,
            AppConstants.Keys.windowTranslucent, AppConstants.Keys.popupTranslucent, AppConstants.Keys.shortcutVerified,
            AppConstants.Keys.useShortcutToSave, AppConstants.Keys.notesPermission, AppConstants.Keys.shortcutsPermission,
            AppConstants.Keys.defaultDestination, AppConstants.Keys.onboardingCompleted, AppConstants.Keys.onboardingStarted,
            AppConstants.Keys.popupWidth, AppConstants.Keys.popupHeight,
            AppConstants.Keys.showsDestinationInPopup, AppConstants.Keys.showsDestinationInWindow
        ]
        XCTAssertEqual(covered, Set(all), "A new key needs a place in the Developer section")
    }

    // MARK: - All flags
    func testResettingAllFlagsKeepsPreferencesAndTheDraft() {
        reset.resetAllFlags()

        for key in flagKeys { XCTAssertFalse(isSet(key), key) }
        for key in DeveloperReset.preferenceKeys { XCTAssertTrue(isSet(key), key) }
        XCTAssertTrue(isSet(frameKey))
        XCTAssertTrue(isSet("someOtherKey"))
    }

    // MARK: - Everything
    func testResettingEverythingClearsFlagsPreferencesDraftAndWindowFrame() {
        reset.resetEverything()

        for key in flagKeys + DeveloperReset.preferenceKeys + [frameKey] { XCTAssertFalse(isSet(key), key) }
    }

    func testResettingEverythingLeavesOtherKeysAlone() {
        reset.resetEverything()

        XCTAssertEqual(defaults.string(forKey: "someOtherKey"), "unrelated")
    }

    func testResettingTwiceOrOnAnEmptyStoreIsHarmless() {
        reset.resetEverything()
        reset.resetEverything()
        reset.resetAllFlags()
        reset.reset(.welcome)

        XCTAssertFalse(isSet(AppConstants.Keys.onboardingCompleted))
    }

    // MARK: - What the app then sees
    func testTheSettingsReturnToTheirDefaultsAfterResettingEverything() {
        let settings = store.settings
        let notes = store.notesSettings
        XCTAssertEqual(settings.fontSize, 21)
        XCTAssertEqual(notes.method, .shortcut)

        reset.resetEverything()

        XCTAssertEqual(settings.fontSize, 15)
        XCTAssertEqual(settings.noteText, "")
        XCTAssertFalse(settings.monospaced)
        XCTAssertFalse(settings.isWindowTranslucent)
        XCTAssertFalse(settings.isPopupTranslucent)
        XCTAssertTrue(settings.showsDestinationInPopup)
        XCTAssertTrue(settings.showsDestinationInWindow)
        XCTAssertEqual(settings.defaultDestinationID, "")
        XCTAssertFalse(notes.isShortcutVerified)
        XCTAssertEqual(notes.method, .appleScript)
        XCTAssertEqual(notes.permission(for: .notes), .unknown)
        XCTAssertEqual(notes.permission(for: .shortcutsEvents), .unknown)
    }

    func testAResetFlagIsSeenAsResetByTheOnboardingState() {
        let onboarding = OnboardingState(defaults: defaults)
        XCTAssertTrue(onboarding.isCompleted)

        reset.reset(.welcome)

        XCTAssertFalse(onboarding.isCompleted)
    }

    func testAReturningUserStillSkipsTheWelcomeUntilTheirSettingsAreGoneToo() {
        var onboarding = OnboardingState(defaults: defaults)
        onboarding.isTesting = false
        reset.reset(.welcome)
        XCTAssertFalse(onboarding.shouldShow(), "Existing settings mark a returning user; that is why Show Now exists")

        reset.resetEverything()
        XCTAssertTrue(onboarding.shouldShow())
    }

    // MARK: - Summaries
    func testSummariesDescribeWhatIsStored() {
        XCTAssertEqual(reset.summary(of: .welcome), "Seen")
        XCTAssertEqual(reset.summary(of: .shortcut), "Verified · sends with Shortcuts")
        XCTAssertEqual(reset.summary(of: .permissions), "Notes: allowed · Shortcuts: denied")
        XCTAssertEqual(reset.summary(of: .destination), "appleNotes")
    }

    func testSummariesDescribeAFreshInstall() {
        reset.resetEverything()

        XCTAssertEqual(reset.summary(of: .welcome), "Not seen yet")
        XCTAssertEqual(reset.summary(of: .shortcut), "Not verified · sends with AppleScript")
        XCTAssertEqual(reset.summary(of: .permissions), "Notes: unknown · Shortcuts: unknown")
        XCTAssertEqual(reset.summary(of: .destination), "None chosen, the first is used")
    }

    func testAnUnreadablePermissionIsSummarisedAsUnknown() {
        defaults.set("nonsense", forKey: AppConstants.Keys.notesPermission)

        XCTAssertEqual(reset.summary(of: .permissions), "Notes: unknown · Shortcuts: denied")
    }

    func testFlagTitles() {
        XCTAssertEqual(DeveloperReset.Flag.allCases.map(\.title), ["Welcome window", "Shortcut", "Remembered permissions", "Destination"])
    }
}
#endif
