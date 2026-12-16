import XCTest
@testable import JotDown

@MainActor
final class NoteEditorModelTests: XCTestCase {
    private var store: TestStore!
    private var runner: FakeScriptRunner!
    private var model: NoteEditorModel!
    private var permissionAlerts = 0

    private var settings: SettingsStore { store.settings }

    override func setUp() async throws {
        store = TestStore()
        runner = FakeScriptRunner()
        permissionAlerts = 0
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
            presentRecovery: { [unowned self] _ in permissionAlerts += 1 }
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
        XCTAssertEqual(model.status, .saved(destination: "Notes"))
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
        XCTAssertEqual(model.status, .saved(destination: "Notes"))
    }

    func testFailureKeepsTheNote() async {
        settings.noteText = "keep me"
        runner.handler = { _ in throw ScriptError.failed("no account") }

        await model.save()

        XCTAssertEqual(settings.noteText, "keep me")
        XCTAssertEqual(model.status, .saveFailed(hint: "Try manual setup"))
        XCTAssertFalse(model.isSaving)
        XCTAssertEqual(permissionAlerts, 0)
    }

    func testDeniedPermissionKeepsTheNoteAndExplains() async {
        settings.noteText = "keep me"
        runner.handler = { _ in throw ScriptError.permissionDenied }

        await model.save()

        XCTAssertEqual(settings.noteText, "keep me")
        XCTAssertEqual(model.status, .actionRequired("Permission denied - Open System Settings"))
        XCTAssertEqual(permissionAlerts, 1)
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

        XCTAssertEqual(model.status, .savedWithWarning("Saved (shortcut failed)"))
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
        XCTAssertEqual(model.status.text, "Saved to Fake!")
        XCTAssertEqual(settings.noteText, "")
    }

    func testTimeoutKeepsTheNote() async {
        let fake = FakeDestination()
        fake.result = .failure(DestinationError.timedOut)
        model = makeModel(resetDelay: .seconds(60), destination: fake)
        settings.noteText = "keep me"

        await model.save()

        XCTAssertEqual(settings.noteText, "keep me")
        XCTAssertEqual(model.status.text, "Timed out - check Fake before retrying")
        XCTAssertFalse(model.isSaving)
    }

    func testFailureShowsTheDestinationsHint() async {
        let fake = FakeDestination()
        fake.result = .failure(DestinationError.failed("offline"))
        model = makeModel(resetDelay: .seconds(60), destination: fake)
        settings.noteText = "keep me"

        await model.save()

        XCTAssertEqual(model.status.text, "Save failed - Check the fake")
    }

    func testWordCount() {
        XCTAssertEqual(NoteEditorModel.wordCount(of: ""), 0)
        XCTAssertEqual(NoteEditorModel.wordCount(of: " \n\t "), 0)
        XCTAssertEqual(NoteEditorModel.wordCount(of: " one  two\nthree\t"), 3)
    }

    func testScrollsOnlyWhenALineIsAddedAtTheEnd() {
        XCTAssertTrue(NoteEditorModel.shouldScrollToEnd(from: "a", to: "a\n"))
        XCTAssertFalse(NoteEditorModel.shouldScrollToEnd(from: "a\n", to: "xa\n"))
        XCTAssertFalse(NoteEditorModel.shouldScrollToEnd(from: "a", to: "ab"))
        XCTAssertFalse(NoteEditorModel.shouldScrollToEnd(from: "a\n", to: "a\n"))
    }

    func testRemainingText() {
        XCTAssertEqual(NoteEditorModel.remainingText(afterSaving: "ab", from: "ab"), "")
        XCTAssertEqual(NoteEditorModel.remainingText(afterSaving: "ab", from: "abcd"), "cd")
        XCTAssertEqual(NoteEditorModel.remainingText(afterSaving: "ab", from: "xab"), "xab")
    }
}
