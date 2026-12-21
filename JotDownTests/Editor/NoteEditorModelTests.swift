import XCTest
import Combine
@testable import JotDown

@MainActor
final class NoteEditorModelTests: XCTestCase {
    private var store: TestStore!
    private var runner: FakeScriptRunner!
    private var model: NoteEditorModel!
    private var opened: [URL] = []
    private let announcer = FakeAnnouncer()
    private var settingsOpened: [String?] = []
    private let pasteboard = NSPasteboard(name: NSPasteboard.Name("JotDownTests.\(UUID().uuidString)"))

    private var settings: SettingsStore { store.settings }

    override func setUp() async throws {
        store = TestStore()
        runner = FakeScriptRunner()
        opened = []
        settingsOpened = []
        model = makeModel(resetDelay: .seconds(60))
    }

    override func tearDown() async throws {
        store.remove()
    }

    private func makeModel(resetDelay: Duration, destination: (any NoteDestination)? = nil) -> NoteEditorModel {
        let model = NoteEditorModel(
            settings: settings,
            destinations: DestinationRegistry(
                [destination ?? AppleNotesDestination(settings: store.notesSettings, runner: runner)],
                settings: settings
            ),
            resetDelay: resetDelay,
            pasteboard: pasteboard,
            open: { [unowned self] url in opened.append(url) },
            announcer: announcer
        )
        model.openDestinationSettings = { [unowned self] focus in settingsOpened.append(focus) }
        return model
    }

    // MARK: - Spoken to VoiceOver
    func testASuccessfulSaveSpeaksTheProgressAndTheResultInFull() async {
        settings.noteText = "hello"
        await model.save()
        XCTAssertEqual(announcer.spoken, ["Sending to Notes…", "Saved to Notes › JotDown"])
    }

    func testASaveWithAWarningSpeaksTheWarning() async {
        let fake = FakeDestination()
        fake.result = .success(SaveReceipt(warning: "Saved with AppleScript instead"))
        model = makeModel(resetDelay: .seconds(60), destination: fake)
        settings.noteText = "hello"
        await model.save()
        XCTAssertEqual(announcer.spoken.last, "Saved with AppleScript instead")
    }

    func testABlankNoteSpeaksThatThereIsNothingToSave() async {
        settings.noteText = " \n"
        await model.save()
        XCTAssertEqual(announcer.spoken, ["Nothing to save"])
    }

    func testAFailureIsLeftToTheBannerToSpeak() async {
        runner.handler = { _ in throw ScriptError.failed("boom") }
        settings.noteText = "keep"
        await model.save()
        XCTAssertEqual(announcer.spoken, ["Sending to Notes…"], "The banner takes the focus and reads itself")
        let banner = try? XCTUnwrap(model.banner)
        XCTAssertEqual(banner.map(AccessibilityText.spoken(banner:)), "Save failed. Couldn't save to Notes. Your draft is safe and still here.")
    }

    func testATimeoutIsLeftToTheBannerToSpeak() async {
        let fake = FakeDestination()
        fake.result = .failure(DestinationError.timedOut)
        model = makeModel(resetDelay: .seconds(60), destination: fake)
        settings.noteText = "keep"
        await model.save()
        XCTAssertEqual(announcer.spoken, ["Sending to Fake…"])
        XCTAssertTrue(model.banner.map(AccessibilityText.spoken(banner:))?.hasPrefix("Timed out. Fake took too long.") == true)
    }

    func testAMissingPermissionIsLeftToTheBannerToSpeak() async {
        runner.handler = { _ in throw ScriptError.permissionDenied }
        let recovery = AppleNotesDestination.permissionRecovery(for: .notes)
        settings.noteText = "keep"
        await model.save()
        XCTAssertEqual(announcer.spoken, ["Sending to Notes…"])
        XCTAssertTrue(model.banner.map(AccessibilityText.spoken(banner:))?.hasPrefix("\(recovery.statusText). \(recovery.title)") == true)
    }

    func testCopyingIsSpoken() {
        settings.noteText = "copy me"
        model.copyNote()
        XCTAssertEqual(announcer.spoken, ["Note copied"])
    }

    func testCopyingABlankNoteSaysNothing() {
        settings.noteText = " "
        model.copyNote()
        XCTAssertTrue(announcer.spoken.isEmpty)
    }

    func testAskingToClearLeavesTheQuestionToTheBanner() {
        settings.noteText = "draft"
        model.requestClearDraft()
        XCTAssertTrue(announcer.spoken.isEmpty)
        XCTAssertEqual(model.banner.map(AccessibilityText.spoken(banner:)), "Clear this draft?. This can't be undone.")
    }

    func testClearingIsSpoken() {
        settings.noteText = "draft"
        model.requestClearDraft()
        announcer.reset()
        model.banner?.action()
        XCTAssertEqual(announcer.spoken, ["Draft cleared"])
    }

    func testCancellingTheClearSaysNothing() {
        settings.noteText = "draft"
        model.requestClearDraft()
        announcer.reset()
        model.banner?.secondaryAction?()
        XCTAssertTrue(announcer.spoken.isEmpty)
    }

    func testTypingSaysNothing() {
        model.textDidChange(to: "a")
        model.textDidChange(to: "ab")
        model.textDidChange(to: "")
        XCTAssertTrue(announcer.spoken.isEmpty)
    }

    func testTheStatusGoingBackToIdleSaysNothingMore() async throws {
        model = makeModel(resetDelay: .milliseconds(20))
        settings.noteText = "hello"
        await model.save()
        let count = announcer.spoken.count
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(announcer.spoken.count, count)
    }

    func testBlankNoteIsNotSaved() async {
        settings.noteText = " \n "
        await model.save()

        XCTAssertEqual(model.status, .nothingToSave)
        XCTAssertTrue(runner.calls.isEmpty)
        XCTAssertEqual(settings.noteText, " \n ")
    }

    func testSuccessClearsTheNoteAndKeepsTheMessage() async {
        settings.noteText = "  hello \n"
        await model.save()
        model.textDidChange(to: settings.noteText) // the view reports the clearing

        XCTAssertEqual(settings.noteText, "")
        XCTAssertEqual(model.status, .saved(destination: "Notes › JotDown"))
        XCTAssertFalse(model.isSaving)
        XCTAssertEqual(runner.calls.first?.input, "<div><p>hello</p></div>")
    }

    func testTextTypedDuringASaveSurvives() async {
        settings.noteText = "first"
        runner.handler = { [settings] _ in
            await MainActor.run { settings.noteText += " second" }
        }

        await model.save()
        model.textDidChange(to: settings.noteText)

        XCTAssertEqual(settings.noteText, " second")
        XCTAssertEqual(model.status, .saved(destination: "Notes › JotDown"))
    }

    func testFailureKeepsTheNote() async {
        settings.noteText = "keep me"
        runner.handler = { _ in throw ScriptError.failed("no account") }

        await model.save()

        XCTAssertEqual(settings.noteText, "keep me")
        XCTAssertEqual(model.status, .saveFailed)
        XCTAssertFalse(model.isSaving)
        XCTAssertEqual(model.banner?.actionTitle, "Try Again")
        XCTAssertEqual(model.banner?.detail, "Your draft is safe and still here.")
    }

    func testDeniedPermissionKeepsTheNoteAndSaysWhatToDo() async {
        settings.noteText = "keep me"
        runner.handler = { _ in throw ScriptError.permissionDenied }
        let recovery = AppleNotesDestination.permissionRecovery(for: .notes)

        await model.save()

        XCTAssertEqual(settings.noteText, "keep me")
        XCTAssertEqual(model.status, .attention("Allow Notes in Settings"))
        XCTAssertEqual(model.banner?.kind, .warning)
        XCTAssertEqual(model.banner?.title, recovery.title)
        XCTAssertEqual(model.banner?.detail, recovery.message)
        XCTAssertEqual(model.banner?.actionTitle, "Open Settings")
        XCTAssertTrue(settingsOpened.isEmpty, "Nothing opens until the user asks")
        XCTAssertFalse(model.isSaving)
    }

    func testAnOldDenialDoesNotStopSavingOnceTheUserAllowedTheApp() async {
        settings.noteText = "note"
        store.notesSettings.record(.denied, for: .notes)

        await model.save()

        XCTAssertNil(model.banner, "The remembered answer is out of date once the user allowed the app")
        XCTAssertEqual(settings.noteText, "")
        XCTAssertEqual(store.notesSettings.permission(for: .notes), .allowed)
    }

    func testTheBannersButtonOpensTheSettingsAtTheProblem() async {
        settings.noteText = "keep me"
        runner.handler = { _ in throw ScriptError.permissionDenied }
        await model.save()

        model.banner?.action()

        XCTAssertEqual(settingsOpened, [AutomationTarget.notes.rawValue])
        XCTAssertTrue(opened.isEmpty, "No page of System Settings is opened by the app any more")
    }

    func testCannotSaveTwiceAtOnce() async {
        settings.noteText = "once"
        runner.handler = { [model] _ in
            let saving = await model!.isSaving
            XCTAssertTrue(saving)
            await model!.save()
        }

        await model.save()

        XCTAssertEqual(runner.calls.count, 1)
    }

    func testShortcutFailureResetsVerification() async {
        store.notesSettings.isShortcutVerified = true
        store.notesSettings.useShortcutToSave = true
        settings.noteText = "note"
        runner.handler = { call in
            if call.script == AppleNotesDestination.shortcutScript { throw ScriptError.failed("gone") }
        }

        await model.save()

        XCTAssertEqual(model.status, .savedWithWarning("Saved directly. The Shortcut didn't respond"))
        XCTAssertFalse(store.notesSettings.isShortcutVerified)
        XCTAssertFalse(store.notesSettings.useShortcutToSave)
        XCTAssertEqual(settings.noteText, "")
    }

    func testMessageResetsAfterTheDelay() async throws {
        model = makeModel(resetDelay: .milliseconds(20))
        await model.save()
        XCTAssertEqual(model.status, .nothingToSave)

        try await Task.sleep(for: .milliseconds(300))

        XCTAssertEqual(model.status, .readyToWrite)
    }

    func testTypingReplacesTheStatus() async {
        await model.save()
        model.textDidChange(to: "a")
        XCTAssertEqual(model.status, .typing)
        model.textDidChange(to: "")
        XCTAssertEqual(model.status, .readyToWrite)
    }

    // MARK: - Destinations
    func testSavesToAnyDestination() async {
        let fake = FakeDestination()
        model = makeModel(resetDelay: .seconds(60), destination: fake)
        settings.monospaced = true
        settings.noteText = " hello "

        await model.save()

        XCTAssertEqual(fake.notes, [Note(text: "hello", monospaced: true)])
        XCTAssertEqual(model.status.text, "Saved to Fake")
        XCTAssertEqual(settings.noteText, "")
    }

    func testTimeoutKeepsTheNote() async {
        let fake = FakeDestination()
        fake.result = .failure(DestinationError.timedOut)
        model = makeModel(resetDelay: .seconds(60), destination: fake)
        settings.noteText = "keep me"

        await model.save()

        XCTAssertEqual(settings.noteText, "keep me")
        XCTAssertEqual(model.status.text, "Timed out")
        XCTAssertEqual(model.banner?.title, "Fake took too long")
        XCTAssertFalse(model.isSaving)
    }

    func testFailureShowsABanner() async {
        let fake = FakeDestination()
        fake.result = .failure(DestinationError.failed("offline"))
        model = makeModel(resetDelay: .seconds(60), destination: fake)
        settings.noteText = "keep me"

        await model.save()

        XCTAssertEqual(model.status.text, "Save failed")
        XCTAssertEqual(model.banner?.title, "Couldn't save to Fake")
    }

    func testWordCount() {
        XCTAssertEqual(NoteEditorModel.wordCount(of: ""), 0)
        XCTAssertEqual(NoteEditorModel.wordCount(of: " \n\t "), 0)
        XCTAssertEqual(NoteEditorModel.wordCount(of: " one  two\nthree\t"), 3)
    }

    func testWordCountKnowsUnicodeSpaces() {
        XCTAssertEqual(NoteEditorModel.wordCount(of: "a\u{00A0}b\u{2028}c\u{3000}d\r\ne"), 5)
        XCTAssertTrue(NoteEditorModel.isBlank("\u{00A0}\u{2029} "))
        XCTAssertFalse(NoteEditorModel.isBlank(" 😀 "))
    }

    func testSendingAndClearingStartANewDraftButAFailureDoesNot() async {
        settings.noteText = "keep"
        runner.handler = { _ in throw ScriptError.failed("x") }
        await model.save()
        XCTAssertEqual(model.draftGeneration, 0)

        runner.handler = { _ in }
        await model.save()
        XCTAssertEqual(model.draftGeneration, 1)

        settings.noteText = "more"
        model.clearDraft()
        XCTAssertEqual(model.draftGeneration, 2)
    }

    func testEditingTheSentTextDuringASendKeepsTheHistory() async {
        settings.noteText = "first"
        runner.handler = { [settings] _ in
            await MainActor.run { settings.noteText = "First" }
        }
        await model.save()

        XCTAssertEqual(settings.noteText, "First")
        XCTAssertEqual(model.draftGeneration, 0)
    }

    func testTypingOnDoesNotPublishTheSameStatusAgain() {
        model.textDidChange(to: "a")
        var publishes = 0
        let watching = model.objectWillChange.sink { publishes += 1 }
        model.textDidChange(to: "ab")
        XCTAssertEqual(publishes, 0)
        watching.cancel()
    }

    func testCountSummary() {
        XCTAssertEqual(NoteEditorModel.countSummary(of: ""), "0 words")
        XCTAssertEqual(NoteEditorModel.countSummary(of: "a"), "1 word · 1 character")
        XCTAssertEqual(NoteEditorModel.countSummary(of: "ab cd"), "2 words · 5 characters")
    }

    // MARK: - Banner
    func testFailureStatusStaysUntilTheUserActs() async throws {
        model = makeModel(resetDelay: .milliseconds(20))
        settings.noteText = "keep"
        runner.handler = { _ in throw ScriptError.failed("x") }
        await model.save()

        try await Task.sleep(for: .milliseconds(200))

        XCTAssertEqual(model.status, .saveFailed)
        XCTAssertNotNil(model.banner)
    }

    func testBannerSurvivesTypingButNotAnEmptyDraftOrASuccessfulSave() async {
        settings.noteText = "keep"
        runner.handler = { _ in throw ScriptError.failed("x") }
        await model.save()

        model.textDidChange(to: "keep more")
        XCTAssertNotNil(model.banner)

        runner.handler = { _ in }
        await model.save()
        XCTAssertNil(model.banner)

        runner.handler = { _ in throw ScriptError.failed("x") }
        settings.noteText = "again"
        await model.save()
        XCTAssertNotNil(model.banner)
        model.textDidChange(to: "")
        XCTAssertNil(model.banner)
    }

    func testTryAgainSavesAgain() async throws {
        settings.noteText = "keep"
        runner.handler = { _ in throw ScriptError.failed("x") }
        await model.save()
        runner.handler = { _ in }

        model.banner?.action()
        try await Task.sleep(for: .milliseconds(200))

        XCTAssertEqual(runner.calls.count, 2)
        XCTAssertEqual(settings.noteText, "")
    }

    // MARK: - Copy and clear
    func testCopyNote() {
        settings.noteText = "copy me"
        model.copyNote()
        XCTAssertEqual(pasteboard.string(forType: .string), "copy me")
    }

    func testCopyIgnoresABlankNote() {
        pasteboard.clearContents()
        settings.noteText = "  \n"
        model.copyNote()
        XCTAssertNil(pasteboard.string(forType: .string))
    }

    func testClearDraftAsksFirst() {
        settings.noteText = "draft"
        model.requestClearDraft()
        XCTAssertEqual(model.banner?.kind, .confirm)
        XCTAssertEqual(settings.noteText, "draft")

        model.banner?.secondaryAction?()
        XCTAssertNil(model.banner)
        XCTAssertEqual(settings.noteText, "draft")

        model.requestClearDraft()
        model.banner?.action()
        XCTAssertEqual(settings.noteText, "")
        XCTAssertNil(model.banner)
        XCTAssertEqual(model.status, .readyToWrite)
    }

    func testTypingWithdrawsTheClearDraftQuestion() {
        settings.noteText = "draft"
        model.requestClearDraft()
        model.textDidChange(to: "draft plus more")
        XCTAssertNil(model.banner)
        XCTAssertEqual(settings.noteText, "draft")
    }

    func testTypingKeepsAFailureBanner() async {
        runner.handler = { _ in throw ScriptError.failed("boom") }
        settings.noteText = "draft"
        await model.save()
        XCTAssertNotNil(model.banner)

        model.textDidChange(to: "draft, edited")
        XCTAssertNotNil(model.banner)
    }

    func testChoosingADestinationIsPublishedBySettings() {
        var changes = 0
        let token = settings.objectWillChange.sink { changes += 1 }
        model.selectDestination(id: "appleNotes")
        XCTAssertGreaterThan(changes, 0)
        token.cancel()
    }

    func testClearDraftIsIgnoredForABlankNote() {
        model.requestClearDraft()
        XCTAssertNil(model.banner)
    }

    func testRemainingText() {
        XCTAssertEqual(NoteEditorModel.remainingText(afterSaving: "ab", from: "ab"), "")
        XCTAssertEqual(NoteEditorModel.remainingText(afterSaving: "ab", from: "abcd"), "cd")
        XCTAssertEqual(NoteEditorModel.remainingText(afterSaving: "ab", from: "xab"), "xab")
    }

    // MARK: - A hidden editor
    func testAFailureIsAnnouncedWhenNoEditorIsOnScreen() async {
        let fake = FakeDestination()
        for error in [DestinationError.failed("x"), .timedOut, .actionRequired(AppleNotesDestination.installRecovery)] {
            fake.result = .failure(error)
            model = makeModel(resetDelay: .seconds(60), destination: fake)
            model.isEditorVisible = { false }
            settings.noteText = "keep"

            await model.save()

            XCTAssertEqual(announcer.spoken.last, model.banner.map(AccessibilityText.spoken(banner:)))
        }
    }

    func testShowingTheEditorAgainRepeatsTheBanner() async {
        let fake = FakeDestination()
        fake.result = .failure(DestinationError.failed("x"))
        model = makeModel(resetDelay: .seconds(60), destination: fake)
        settings.noteText = "keep"
        await model.save()
        let first = model.banner?.id

        model.repeatBanner()

        XCTAssertNotNil(model.banner)
        XCTAssertNotEqual(model.banner?.id, first)
    }
}


// MARK: - Choosing how notes are sent
@MainActor
final class NoteEditorModelMethodTests: XCTestCase {
    private var store: TestStore!
    private var destination: FakeMethodDestination!
    private var model: NoteEditorModel!
    private var settingsOpened: [String?] = []
    private let announcer = FakeAnnouncer()

    private let recovery = Recovery(title: "Fix it", message: "Explained", statusText: "Fix it in Settings", focus: "row")

    override func setUp() async throws {
        store = TestStore()
        destination = FakeMethodDestination()
        settingsOpened = []
        model = NoteEditorModel(
            settings: store.settings,
            destinations: DestinationRegistry([destination], settings: store.settings),
            resetDelay: .seconds(60),
            pasteboard: NSPasteboard(name: NSPasteboard.Name("JotDownTests.\(UUID().uuidString)")),
            announcer: announcer
        )
        model.openDestinationSettings = { [unowned self] focus in settingsOpened.append(focus) }
    }

    override func tearDown() async throws {
        store.remove()
    }

    func testAMethodWhichCannotBeUsedSpeaksWhatToFix() {
        destination.blocked["second"] = recovery
        model.selectSaveMethod(id: "second")
        XCTAssertEqual(announcer.spoken, ["Fix it in Settings"])
    }

    func testAMethodWhichCanBeUsedSaysNothing() {
        model.selectSaveMethod(id: "second")
        XCTAssertTrue(announcer.spoken.isEmpty)
    }

    func testTheMethodsComeFromTheDestination() {
        XCTAssertEqual(model.saveMethods.map(\.title), ["First", "Second"])
        XCTAssertEqual(model.currentSaveMethodID, "first")
        XCTAssertEqual(model.currentMethodTitle, "First")
    }

    func testADestinationWithoutMethodsHasNone() {
        let plain = NoteEditorModel(
            settings: store.settings,
            destinations: DestinationRegistry([FakeDestination()], settings: store.settings)
        )

        XCTAssertTrue(plain.saveMethods.isEmpty)
        XCTAssertNil(plain.currentSaveMethodID)
        XCTAssertNil(plain.currentMethodTitle)
    }

    func testChoosingAMethodWhichCanBeUsedSwitchesAndOpensNothing() {
        model.selectSaveMethod(id: "second")

        XCTAssertEqual(model.currentSaveMethodID, "second")
        XCTAssertEqual(model.currentMethodTitle, "Second")
        XCTAssertTrue(settingsOpened.isEmpty)
        XCTAssertEqual(model.status, .readyToWrite)
    }

    func testChoosingAMethodWhichCannotBeUsedKeepsTheOldOneAndOpensTheSettings() {
        destination.blocked["second"] = recovery

        model.selectSaveMethod(id: "second")

        XCTAssertEqual(model.currentSaveMethodID, "first")
        XCTAssertEqual(settingsOpened, ["row"])
    }

    func testChoosingAMethodWhichCannotBeUsedSaysWhyInTheStatusBar() {
        destination.blocked["second"] = recovery

        model.selectSaveMethod(id: "second")

        XCTAssertEqual(model.status, .attention("Fix it in Settings"))
        XCTAssertNil(model.banner, "The settings open at once, so there is nothing to click")
    }

    func testTheStatusBarMessageGoesAwayByItself() async throws {
        let quick = NoteEditorModel(
            settings: store.settings,
            destinations: DestinationRegistry([destination], settings: store.settings),
            resetDelay: .milliseconds(20),
            pasteboard: NSPasteboard(name: NSPasteboard.Name("JotDownTests.\(UUID().uuidString)"))
        )
        destination.blocked["second"] = recovery

        quick.selectSaveMethod(id: "second")
        try await Task.sleep(for: .milliseconds(300))

        XCTAssertEqual(quick.status, .readyToWrite)
    }

    func testAMethodWithoutAFocusStillOpensTheSettings() {
        destination.blocked["second"] = Recovery(title: "t", message: "m", statusText: "s", focus: nil)

        model.selectSaveMethod(id: "second")

        XCTAssertEqual(settingsOpened.count, 1)
        XCTAssertNil(settingsOpened[0])
    }

    func testChoosingTheMethodInUseOpensNothing() {
        model.selectSaveMethod(id: "first")

        XCTAssertTrue(settingsOpened.isEmpty)
        XCTAssertEqual(model.currentSaveMethodID, "first")
    }

    func testTheMethodCanBeChosenAfterTheProblemIsFixed() {
        destination.blocked["second"] = recovery
        model.selectSaveMethod(id: "second")
        XCTAssertEqual(model.currentSaveMethodID, "first")

        destination.blocked["second"] = nil
        model.selectSaveMethod(id: "second")

        XCTAssertEqual(model.currentSaveMethodID, "second")
        XCTAssertEqual(settingsOpened.count, 1)
    }

    func testChoosingAMethodChangesTheModelSoTheViewUpdates() {
        var changes = 0
        let observation = model.objectWillChange.sink { changes += 1 }

        model.selectSaveMethod(id: "second")

        XCTAssertGreaterThan(changes, 0)
        observation.cancel()
    }

    func testSendingWithAMethodWhichCannotBeUsedExplainsAndSavesNothing() async {
        store.settings.noteText = "keep me"
        destination.blocked["first"] = recovery

        await model.save()

        XCTAssertTrue(destination.notes.isEmpty)
        XCTAssertEqual(store.settings.noteText, "keep me")
        XCTAssertEqual(model.status, .attention("Fix it in Settings"))
        XCTAssertEqual(model.banner?.title, "Fix it")
        XCTAssertEqual(model.banner?.detail, "Explained")
        XCTAssertEqual(model.banner?.actionTitle, "Open Settings")
        XCTAssertTrue(settingsOpened.isEmpty, "Sending explains; the user decides whether to open the settings")
        XCTAssertFalse(model.isSaving)
    }

    func testTheBannerOnSendOpensTheSettingsAtTheProblem() async {
        store.settings.noteText = "keep me"
        destination.blocked["first"] = recovery
        await model.save()

        model.banner?.action()

        XCTAssertEqual(settingsOpened, ["row"])
    }

    func testTheSendMessageStaysUntilTheUserActs() async throws {
        store.settings.noteText = "keep me"
        destination.blocked["first"] = recovery
        await model.save()

        try await Task.sleep(for: .milliseconds(100))

        XCTAssertEqual(model.status, .attention("Fix it in Settings"))
        XCTAssertNotNil(model.banner)
    }

    func testSendingWorksAgainAfterTheProblemIsFixed() async {
        store.settings.noteText = "note"
        destination.blocked["first"] = recovery
        await model.save()

        destination.blocked["first"] = nil
        await model.save()

        XCTAssertEqual(destination.notes.map(\.text), ["note"])
        XCTAssertEqual(store.settings.noteText, "")
        XCTAssertNil(model.banner)
    }

    func testSendingNothingDoesNotComplainAboutTheMethod() async {
        destination.blocked["first"] = recovery
        store.settings.noteText = "   "

        await model.save()

        XCTAssertNil(model.banner)
        XCTAssertEqual(model.status, .nothingToSave)
    }

    func testSendingWithAUsableMethodSavesWithoutAnyMessage() async {
        store.settings.noteText = "note"

        await model.save()

        XCTAssertEqual(destination.notes.map(\.text), ["note"])
        XCTAssertNil(model.banner)
        XCTAssertTrue(settingsOpened.isEmpty)
    }
}

// MARK: - The pill follows the settings
@MainActor
final class NoteEditorModelFollowsSettingsTests: XCTestCase {
    private var store: TestStore!
    private var runner: FakeScriptRunner!
    private var destination: AppleNotesDestination!
    private var model: NoteEditorModel!
    private var changes = 0
    private var observation: AnyCancellable?

    override func setUp() async throws {
        store = TestStore()
        runner = FakeScriptRunner()
        destination = AppleNotesDestination(settings: store.notesSettings, runner: runner)
        model = NoteEditorModel(
            settings: store.settings,
            destinations: DestinationRegistry([destination], settings: store.settings),
            resetDelay: .seconds(60),
            pasteboard: NSPasteboard(name: NSPasteboard.Name("JotDownTests.\(UUID().uuidString)"))
        )
        changes = 0
        observation = model.objectWillChange.sink { [unowned self] in changes += 1 }
    }

    /// The model passes changes on from the main queue, after the setting has changed
    private func settle() async {
        try? await Task.sleep(for: .milliseconds(100))
    }

    override func tearDown() async throws {
        observation?.cancel()
        store.remove()
    }

    func testChoosingTheMethodInTheSettingsUpdatesThePill() async {
        XCTAssertEqual(model.currentMethodTitle, "AppleScript")

        store.notesSettings.method = .shortcut
        await settle()

        XCTAssertGreaterThan(changes, 0, "The editor's views only redraw when the model says it changed")
        XCTAssertEqual(model.currentSaveMethodID, "shortcut")
        XCTAssertEqual(model.currentMethodTitle, "Shortcuts")
    }

    func testChoosingTheMethodInTheSettingsBackAgainUpdatesThePillAgain() async {
        store.notesSettings.method = .shortcut
        changes = 0

        store.notesSettings.method = .appleScript
        await settle()

        XCTAssertGreaterThan(changes, 0)
        XCTAssertEqual(model.currentMethodTitle, "AppleScript")
    }

    func testLosingVerificationInTheSettingsUpdatesThePillToo() async {
        store.notesSettings.isShortcutVerified = true
        store.notesSettings.method = .shortcut
        changes = 0

        store.notesSettings.isShortcutVerified = false
        await settle()

        XCTAssertGreaterThan(changes, 0)
        XCTAssertEqual(model.currentMethodTitle, "AppleScript", "Without verification the method goes back to AppleScript")
    }

    func testChoosingInThePillStillUpdatesIt() {
        store.notesSettings.isShortcutVerified = true
        changes = 0

        model.selectSaveMethod(id: "shortcut")

        XCTAssertGreaterThan(changes, 0)
        XCTAssertEqual(model.currentMethodTitle, "Shortcuts")
        XCTAssertEqual(store.notesSettings.method, .shortcut, "The settings follow the pill")
    }

    func testRememberedPermissionsReachTheModelToo() async {
        store.notesSettings.record(.denied, for: .notes)
        await settle()

        XCTAssertGreaterThan(changes, 0)
    }

    func testAnUnrelatedSettingDoesNotRedrawTheEditorThroughTheDestination() {
        let plain = NoteEditorModel(
            settings: store.settings,
            destinations: DestinationRegistry([FakeDestination()], settings: store.settings)
        )
        var plainChanges = 0
        let plainObservation = plain.objectWillChange.sink { plainChanges += 1 }

        store.notesSettings.method = .shortcut

        XCTAssertEqual(plainChanges, 0, "A model only follows its own destinations")
        plainObservation.cancel()
    }

    func testEveryDestinationOfTheRegistryIsFollowed() async {
        let first = FakeMethodDestination()
        let second = FakeDestination(id: "other", name: "Other")
        let both = NoteEditorModel(
            settings: store.settings,
            destinations: DestinationRegistry([second, first], settings: store.settings)
        )
        var seen = 0
        let bothObservation = both.objectWillChange.sink { seen += 1 }

        first.changeSubject.send()
        await settle()

        XCTAssertEqual(seen, 1)
        bothObservation.cancel()
    }
}
