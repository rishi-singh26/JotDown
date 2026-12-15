import XCTest
@testable import JotDown

@MainActor
final class NoteEditorModelTests: XCTestCase {
    private var store: TestStore!
    private var runner: FakeScriptRunner!
    private var model: NoteEditorModel!
    private var permissionAlerts = 0

    private var controller: AppController { store.controller }

    override func setUp() async throws {
        store = TestStore()
        runner = FakeScriptRunner()
        permissionAlerts = 0
        model = makeModel(resetDelay: .seconds(60))
    }

    override func tearDown() async throws {
        store.remove()
    }

    private func makeModel(resetDelay: Duration) -> NoteEditorModel {
        NoteEditorModel(
            controller: controller,
            scripts: AppleScriptManager(runner: runner),
            resetDelay: resetDelay,
            onPermissionDenied: { [unowned self] in permissionAlerts += 1 }
        )
    }

    func testBlankNoteIsNotSaved() async {
        controller.noteText = " \n "
        await model.save()

        XCTAssertEqual(model.status, .nothingToSave)
        XCTAssertTrue(runner.calls.isEmpty)
        XCTAssertEqual(controller.noteText, " \n ")
    }

    func testSuccessClearsTheNoteAndKeepsTheMessage() async {
        controller.noteText = "  hello \n"
        await model.save()
        model.textDidChange(to: controller.noteText) // the view reports the clearing

        XCTAssertEqual(controller.noteText, "")
        XCTAssertEqual(model.status, .savedToNotes)
        XCTAssertFalse(model.isSaving)
        XCTAssertEqual(runner.calls.first?.input, "<div><p>hello</p></div>")
    }

    func testTextTypedDuringASaveSurvives() async {
        controller.noteText = "first"
        runner.handler = { [controller] _ in
            await MainActor.run { controller.noteText += " second" }
        }

        await model.save()
        model.textDidChange(to: controller.noteText)

        XCTAssertEqual(controller.noteText, " second")
        XCTAssertEqual(model.status, .savedToNotes)
    }

    func testFailureKeepsTheNote() async {
        controller.noteText = "keep me"
        runner.handler = { _ in throw ScriptError.failed("no account") }

        await model.save()

        XCTAssertEqual(controller.noteText, "keep me")
        XCTAssertEqual(model.status, .saveFailed)
        XCTAssertFalse(model.isSaving)
        XCTAssertEqual(permissionAlerts, 0)
    }

    func testDeniedPermissionKeepsTheNoteAndExplains() async {
        controller.noteText = "keep me"
        runner.handler = { _ in throw ScriptError.permissionDenied }

        await model.save()

        XCTAssertEqual(controller.noteText, "keep me")
        XCTAssertEqual(model.status, .permissionDenied)
        XCTAssertEqual(permissionAlerts, 1)
        XCTAssertFalse(model.isSaving)
    }

    func testCannotSaveTwiceAtOnce() async {
        controller.noteText = "once"
        runner.handler = { [model] _ in
            let saving = await model!.isSaving
            XCTAssertTrue(saving)
            await model!.save()
        }

        await model.save()

        XCTAssertEqual(runner.calls.count, 1)
    }

    func testShortcutFailureResetsVerification() async {
        controller.isShortcutVerified = true
        controller.useShortcutToSave = true
        controller.noteText = "note"
        runner.handler = { call in
            if call.script == AppleScriptManager.shortcutScript { throw ScriptError.failed("gone") }
        }

        await model.save()

        XCTAssertEqual(model.status, .savedShortcutFailed)
        XCTAssertFalse(controller.isShortcutVerified)
        XCTAssertFalse(controller.useShortcutToSave)
        XCTAssertEqual(controller.noteText, "")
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
