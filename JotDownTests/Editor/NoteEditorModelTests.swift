import XCTest
@testable import JotDown

@MainActor
final class NoteEditorModelTests: XCTestCase {
    private var store: TestStore!
    private var runner: FakeScriptRunner!
    private var model: NoteEditorModel!
    private var opened: [URL] = []
    private let pasteboard = NSPasteboard(name: NSPasteboard.Name("JotDownTests.\(UUID().uuidString)"))

    private var settings: SettingsStore { store.settings }

    override func setUp() async throws {
        store = TestStore()
        runner = FakeScriptRunner()
        opened = []
        model = makeModel(resetDelay: .seconds(60))
    }

    override func tearDown() async throws {
        store.remove()
    }

    private func makeModel(resetDelay: Duration, destination: (any NoteDestination)? = nil) -> NoteEditorModel {
        NoteEditorModel(
            settings: settings,
            destinations: DestinationRegistry(
                [destination ?? AppleNotesDestination(settings: store.notesSettings, runner: runner)],
                settings: settings
            ),
            resetDelay: resetDelay,
            pasteboard: pasteboard,
            open: { [unowned self] url in opened.append(url) }
        )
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

    func testDeniedPermissionKeepsTheNoteAndExplains() async {
        settings.noteText = "keep me"
        runner.handler = { _ in throw ScriptError.permissionDenied }

        await model.save()

        XCTAssertEqual(settings.noteText, "keep me")
        XCTAssertEqual(model.status, .actionRequired)
        XCTAssertEqual(model.banner?.actionTitle, "Open…")
        model.banner?.action()
        XCTAssertEqual(opened, [AppleNotesDestination.permissionRecovery.actionURL])
        XCTAssertFalse(model.isSaving)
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
}
