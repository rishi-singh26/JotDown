//
//  NoteTextView.swift
//  JotDown
//

import SwiftUI
import AppKit

/// A plain text editor whose first line is styled as the title
struct NoteTextView: NSViewRepresentable {
    /// Space around the text; the text container adds 5 points on each side
    static let inset = NSSize(width: 17, height: 10)
    static let linePadding: CGFloat = 5

    @Binding var text: String
    let fontSize: CGFloat
    let monospaced: Bool
    /// Height of what floats over the top of the editor; the text starts below it and scrolls beneath it
    var topInset: CGFloat = 0
    /// What the empty note asks for. The visible prompt is hidden from VoiceOver, which reads this instead
    var placeholder = ""
    /// Goes up when the draft is sent or cleared, which also ends its undo history. A closure, because
    /// a hidden editor may not be updated and still has to know when it is shown
    var draftGeneration: () -> Int = { 0 }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.automaticallyAdjustsContentInsets = false

        let textView = NoteNSTextView(frame: .zero)
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.lineFragmentPadding = Self.linePadding
        textView.textContainerInset = Self.inset

        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.insertionPointColor = Theme.caret
        Self.configureAccessibility(of: textView, placeholder: placeholder)
        textView.delegate = context.coordinator

        scrollView.documentView = textView

        let coordinator = context.coordinator
        coordinator.load(textView)
        textView.onShow = { [weak coordinator, weak textView] in
            guard let coordinator, let textView else { return }
            coordinator.update(textView, evenIfHidden: true)
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        let coordinator = context.coordinator
        coordinator.parent = self
        applyTopInset(to: scrollView)
        Self.configureAccessibility(of: textView, placeholder: placeholder)

        coordinator.update(textView)
    }

    static func configureAccessibility(of textView: NSTextView, placeholder: String) {
        textView.setAccessibilityLabel(AccessibilityText.noteLabel)
        textView.setAccessibilityHelp(AccessibilityText.noteHelp)
        textView.setAccessibilityPlaceholderValue(placeholder.isEmpty ? nil : placeholder)
    }

    private func applyTopInset(to scrollView: NSScrollView) {
        let old = scrollView.contentInsets.top
        guard old != topInset else { return }
        let wasAtTop = scrollView.contentView.bounds.origin.y <= -old + 1
        scrollView.contentInsets = NSEdgeInsets(top: topInset, left: 0, bottom: 0, right: 0)
        (scrollView.documentView as? NoteNSTextView)?.topInset = topInset
        if wasAtTop {
            scrollView.contentView.scroll(to: NSPoint(x: 0, y: -topInset))
            scrollView.reflectScrolledClipView(scrollView.contentView)
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        struct Style: Equatable {
            let size: CGFloat
            let monospaced: Bool
        }

        var parent: NoteTextView
        var isUpdating = false
        /// The edit which is about to change the text, so only what it touched gets a new look
        private var pendingEdit: NSRange?
        private(set) var appliedStyle: Style?
        /// The draft as the text view last had it, so it is not read out of the view to be compared
        private var syncedText = ""
        private var generation = 0
        /// One for each editor, so its history outlives the popover's window
        let undoManager = UndoManager()
        private weak var textView: NSTextView?
        /// The changes arriving from the other editor since this one was last typed in, which are
        /// one step of its undo history
        private var outsideChanges: OutsideChanges?

        /// The text as it was before them. A class, as the undo manager needs an object to file the step under
        private final class OutsideChanges {
            let before: String
            init(before: String) { self.before = before }
        }

        init(_ parent: NoteTextView) {
            self.parent = parent
            super.init()
            // A TextKit 2 view does not tell its delegate about undo and redo, which change the draft too
            for name in [Notification.Name.NSUndoManagerDidUndoChange, .NSUndoManagerDidRedoChange] {
                NotificationCenter.default.addObserver(self, selector: #selector(didUndoOrRedo), name: name, object: undoManager)
            }
        }

        @objc private func didUndoOrRedo() {
            guard let textView else { return }
            outsideChanges = nil
            pendingEdit = nil
            textDidChange(Notification(name: NSText.didChangeNotification, object: textView))
        }

        func undoManager(for view: NSTextView) -> UndoManager? {
            undoManager
        }

        // MARK: - Following the draft
        /// Puts the draft in the view, with the caret at its end and nothing to undo
        func load(_ textView: NSTextView) {
            self.textView = textView
            generation = parent.draftGeneration()
            replaceAll(of: textView, with: parent.text, caret: .max)
        }

        /// Brings the view up to date with what happened to the draft elsewhere. A hidden editor waits
        /// until it is shown
        func update(_ textView: NSTextView, evenIfHidden: Bool = false) {
            guard !textView.hasMarkedText() else { return }
            if generation != parent.draftGeneration() {
                // Sent or cleared: the undo steps must not bring the old note back
                generation = parent.draftGeneration()
                replaceAll(of: textView, with: parent.text, caret: textView.selectedRange().location)
            } else if evenIfHidden || textView.window?.isVisible == true, parent.text != syncedText {
                sync(textView, to: parent.text)
            }
            if appliedStyle != Style(size: parent.fontSize, monospaced: parent.monospaced) {
                restyle(textView)
            }
        }

        private func replaceAll(of textView: NSTextView, with text: String, caret: Int) {
            isUpdating = true
            textView.string = text
            textView.setSelectedRange(NSRange(location: min(caret, (text as NSString).length), length: 0))
            undoManager.removeAllActions()
            outsideChanges = nil
            syncedText = text
            pendingEdit = nil
            restyle(textView)
            isUpdating = false
        }

        /// Shows a change made in the other editor. However many arrive before this one is typed in,
        /// a single undo takes them all back
        func sync(_ textView: NSTextView, to text: String) {
            // The view still has what was last agreed with the draft
            let shown = syncedText
            syncedText = text
            if let run = outsideChanges {
                // Back where it started, so there is nothing left to undo
                if text == run.before {
                    undoManager.removeAllActions(withTarget: run)
                    outsideChanges = nil
                }
            } else if text != shown {
                let run = OutsideChanges(before: shown)
                textView.breakUndoCoalescing()
                registerUndo(of: run)
                outsideChanges = run
            }
            replaceDifference(in: textView, with: text)
        }

        private func registerUndo(of changes: OutsideChanges) {
            // Outside an undo, a step of its own which is closed at once: the group of an event would stay
            // open until the next one, and take what is typed then with it
            let groupsByEvent = undoManager.groupsByEvent
            let isSeparateStep = undoManager.groupingLevel == 0
            if isSeparateStep {
                undoManager.groupsByEvent = false
                undoManager.beginUndoGrouping()
            }
            undoManager.registerUndo(withTarget: changes) { [weak self] _ in
                MainActor.assumeIsolated { self?.takeBack(changes) }
            }
            if isSeparateStep {
                undoManager.endUndoGrouping()
                undoManager.groupsByEvent = groupsByEvent
            }
        }

        /// Undo, and by registering the way back also redo, of changes from the other editor.
        /// `syncedText` stays, so that the draft is given the result as it is after any undo
        private func takeBack(_ changes: OutsideChanges) {
            guard let textView else { return }
            var current = textView.string
            current.makeContiguousUTF8()
            registerUndo(of: OutsideChanges(before: current))
            replaceDifference(in: textView, with: changes.before)
        }

        /// Replaces only what differs, so that the caret and the older undo steps still fit
        private func replaceDifference(in textView: NSTextView, with text: String) {
            guard let storage = textView.textStorage else { return }
            let old: NSString = storage.mutableString
            let new = text as NSString
            guard let change = TextChange(from: old, to: new) else { return }

            let selection = textView.selectedRange()
            let start = change.position(of: selection.location, from: old, to: new)
            let end = selection.length > 0
                ? max(start, change.position(of: NSMaxRange(selection), from: old, to: new))
                : start

            isUpdating = true
            undoManager.disableUndoRegistration()
            storage.replaceCharacters(in: change.oldRange, with: new.substring(with: change.newRange))
            textView.didChangeText()
            textView.setSelectedRange(NSRange(location: start, length: end - start))
            restyle(textView, edit: change.newRange)
            undoManager.enableUndoRegistration()
            pendingEdit = nil
            isUpdating = false
        }

        func textView(_ textView: NSTextView, shouldChangeTextIn affectedCharRange: NSRange, replacementString: String?) -> Bool {
            // Typing here ends the run of changes from elsewhere
            if !isUpdating { outsideChanges = nil }
            // While text is composed the edit is not a plain replacement, so the next restyle is a full one
            if textView.hasMarkedText() || replacementString == nil {
                pendingEdit = nil
            } else {
                pendingEdit = NSRange(location: affectedCharRange.location, length: (replacementString! as NSString).length)
            }
            return true
        }

        func textDidChange(_ notification: Notification) {
            guard !isUpdating, let textView = notification.object as? NSTextView else { return }
            // Text being composed (for example with an input method) is not part of the draft yet
            guard !textView.hasMarkedText() else { return }
            restyle(textView, edit: pendingEdit)
            pendingEdit = nil
            // A native string: the one the view hands out is slow to compare and to go through
            var text = textView.string
            text.makeContiguousUTF8()
            let draft = parent.text
            // The draft moved on while this view could not follow, as it cannot while text is composed.
            // Only what was typed here goes into it, so that nothing sent or typed elsewhere is undone
            if generation != parent.draftGeneration() || draft != syncedText {
                let merged = TextChange.merge(base: syncedText, mine: text, theirs: draft)
                syncedText = text
                parent.text = merged
                update(textView, evenIfHidden: true)
                return
            }
            syncedText = text
            if draft != text {
                parent.text = text
            }
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard !isUpdating, let textView = notification.object as? NSTextView, !textView.hasMarkedText() else { return }
            updateTypingAttributes(of: textView)
        }

        /// Gives the text the body look and the first line the title look. Without `edit`, all of it
        func restyle(_ textView: NSTextView, edit: NSRange? = nil) {
            guard !textView.hasMarkedText(), let storage = textView.textStorage else { return }
            let style = Style(size: parent.fontSize, monospaced: parent.monospaced)
            let string: NSString = storage.mutableString
            let layout = NoteTextStyler.titleLayout(in: string)

            var range = NSRange(location: 0, length: storage.length)
            // A style change touches everything; so does an edit which cannot be placed in the text
            if let edit, appliedStyle == style, edit.location <= storage.length {
                range = NoteTextStyler.dirtyRange(edit: edit, in: string)
            }

            storage.beginEditing()
            storage.setAttributes(NoteTextStyler.bodyAttributes(size: style.size, monospaced: style.monospaced), range: range)
            let titleRange = NSIntersectionRange(range, layout.paragraph)
            if titleRange.length > 0 {
                storage.addAttributes(NoteTextStyler.titleAttributes(size: style.size, monospaced: style.monospaced), range: titleRange)
            }
            storage.endEditing()
            appliedStyle = style
            updateTypingAttributes(of: textView)
        }

        private func updateTypingAttributes(of textView: NSTextView) {
            guard let style = appliedStyle, let storage = textView.textStorage else { return }
            let layout = NoteTextStyler.titleLayout(in: storage.mutableString)
            let caret = textView.selectedRange().location
            textView.typingAttributes = NoteTextStyler.isTitle(caret: caret, in: layout)
                ? NoteTextStyler.titleAttributes(size: style.size, monospaced: style.monospaced)
                : NoteTextStyler.bodyAttributes(size: style.size, monospaced: style.monospaced)
        }
    }
}

/// Where two versions of a text differ, in whole characters
struct TextChange: Equatable {
    let oldRange: NSRange
    let newRange: NSRange

    /// nil when the two are the same
    init?(from old: NSString, to new: NSString) {
        let a = Self.units(of: old), b = Self.units(of: new)
        let shortest = min(a.count, b.count)
        var prefix = 0
        while prefix < shortest, a[prefix] == b[prefix] { prefix += 1 }
        guard prefix < a.count || prefix < b.count else { return nil }
        var suffix = 0
        while suffix < shortest - prefix, a[a.count - 1 - suffix] == b[b.count - 1 - suffix] { suffix += 1 }

        // Widened until neither end cuts a character, such as an emoji, of either text in two
        var moved = true
        while moved {
            moved = false
            for string in [old, new] {
                if prefix < string.length {
                    let start = string.rangeOfComposedCharacterSequence(at: prefix).location
                    if start < prefix { prefix = start; moved = true }
                }
                let end = string.length - suffix
                if suffix > 0 {
                    let character = string.rangeOfComposedCharacterSequence(at: end)
                    if character.location < end { suffix = string.length - NSMaxRange(character); moved = true }
                }
            }
        }
        oldRange = NSRange(location: prefix, length: a.count - suffix - prefix)
        newRange = NSRange(location: prefix, length: b.count - suffix - prefix)
    }

    /// What was changed from `base` to `mine`, made to `theirs`, which has changed from `base` as well
    static func merge(base: String, mine: String, theirs: String) -> String {
        let base = base as NSString, mine = mine as NSString
        guard let typed = TextChange(from: base, to: mine) else { return theirs }
        guard let other = TextChange(from: base, to: theirs as NSString) else { return mine as String }
        let new = theirs as NSString
        let start = other.position(of: typed.oldRange.location, from: base, to: new)
        let end = max(start, other.position(of: NSMaxRange(typed.oldRange), from: base, to: new))
        var merged = (theirs as NSString).replacingCharacters(
            in: NSRange(location: start, length: end - start),
            with: mine.substring(with: typed.newRange)
        )
        merged.makeContiguousUTF8()
        return merged
    }

    /// Where the caret belongs in the new text. Inside what changed, which can be two edits far apart and
    /// all that is between them, it stays behind the text it was behind
    func position(of caret: Int, from old: NSString, to new: NSString) -> Int {
        guard caret > oldRange.location, caret < NSMaxRange(oldRange) else { return position(after: caret) }

        let length = min(caret, 32)
        let before = old.substring(with: NSRange(location: caret - length, length: length))
        let start = max(0, oldRange.location - length)
        let end = NSMaxRange(newRange)
        let split = min(max(caret, start), end)
        // The nearest place on each side of where it was
        let found = [
            new.range(of: before, options: [.literal, .backwards], range: NSRange(location: start, length: split - start)),
            new.range(of: before, options: .literal, range: NSRange(location: max(start, split - length), length: end - max(start, split - length)))
        ]
        .filter { $0.location != NSNotFound }
        .map(NSMaxRange)
        .min { abs($0 - caret) < abs($1 - caret) }

        let position = found ?? min(caret, end)
        guard position < new.length else { return new.length }
        return new.rangeOfComposedCharacterSequence(at: position).location
    }

    /// Where a position of the old text is in the new one
    func position(after position: Int) -> Int {
        if position >= NSMaxRange(oldRange) { return position + newRange.length - oldRange.length }
        if position <= oldRange.location { return position }
        return NSMaxRange(newRange)
    }

    private static func units(of string: NSString) -> [unichar] {
        [unichar](unsafeUninitializedCapacity: string.length) { buffer, count in
            if let base = buffer.baseAddress { string.getCharacters(base, range: NSRange(location: 0, length: string.length)) }
            count = string.length
        }
    }
}

/// Takes the keyboard focus every time it is shown, as the popover reuses it
final class NoteNSTextView: NSTextView {
    private var hasScrolledToEnd = false
    /// Called when the editor comes on screen or is about to be typed in
    var onShow: () -> Void = {}
    private var windowObservers: [NSObjectProtocol] = []

    /// Makes text which is still being composed part of the text, for example before sending
    @objc func commitComposition() {
        guard hasMarkedText() else { return }
        unmarkText()
        delegate?.textDidChange?(Notification(name: NSText.didChangeNotification, object: self))
    }
    /// The part of the visible area covered by the floating top bar
    var topInset: CGFloat = 0

    /// The scroll view counts the area under the top bar as visible, so keep the caret out of it
    override func scrollRangeToVisible(_ range: NSRange) {
        super.scrollRangeToVisible(range)
        guard topInset > 0, let scrollView = enclosingScrollView, var rect = rect(of: range) else { return }
        let clip = scrollView.contentView
        rect.origin.y += textContainerOrigin.y
        if rect.minY < clip.bounds.origin.y + topInset {
            clip.scroll(to: NSPoint(x: clip.bounds.origin.x, y: rect.minY - topInset))
            scrollView.reflectScrolledClipView(clip)
        }
    }

    /// Where the text is, in text container coordinates. Never touches `layoutManager`,
    /// which would switch a TextKit 2 view to TextKit 1 for good
    private func rect(of range: NSRange) -> NSRect? {
        let length = textStorage?.length ?? 0
        guard length > 0 else { return nil }
        // A caret has no characters; use the one it sits next to
        let characters = range.length > 0 ? range : NSRange(location: min(range.location, length - 1), length: 1)

        if let layout = textLayoutManager, let content = layout.textContentManager,
           let start = content.location(content.documentRange.location, offsetBy: characters.location),
           let end = content.location(start, offsetBy: characters.length),
           let textRange = NSTextRange(location: start, end: end) {
            var result: NSRect?
            layout.enumerateTextSegments(in: textRange, type: .standard, options: []) { _, frame, _, _ in
                result = result.map { $0.union(frame) } ?? frame
                return true
            }
            return result
        }
        guard let layoutManager, let textContainer else { return nil }
        let glyphs = layoutManager.glyphRange(forCharacterRange: characters, actualCharacterRange: nil)
        return layoutManager.boundingRect(forGlyphRange: glyphs, in: textContainer)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        observe(window)
        guard window != nil else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, let window = self.window else { return }
            self.onShow()
            window.makeFirstResponder(self)
            // VoiceOver stays where it was unless told that the editor took the focus
            NSAccessibility.post(element: self, notification: .focusedUIElementChanged)
            if !self.hasScrolledToEnd {
                self.hasScrolledToEnd = true
                self.scrollRangeToVisible(self.selectedRange())
            }
        }
    }
}

extension NoteNSTextView {
    /// Brings the editor of a view which is about to be shown up to date, so it never shows an old draft
    static func prepareEditor(in view: NSView?) {
        view?.firstDescendant(ofType: NoteNSTextView.self)?.onShow()
    }

    private func observe(_ window: NSWindow?) {
        windowObservers.forEach(NotificationCenter.default.removeObserver)
        windowObservers = []
        guard let window else { return }
        windowObservers = [NSWindow.didBecomeKeyNotification, NSWindow.didChangeOcclusionStateNotification].map { name in
            NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, self.window?.isVisible == true else { return }
                    self.onShow()
                }
            }
        }
    }

    /// Puts the keyboard and the VoiceOver cursor back in the editor, for example after a banner closed
    /// and took the button which had them. Returns whether there was an editor
    @discardableResult
    static func focusEditor(in window: NSWindow?) -> Bool {
        guard let window, let editor = window.contentView?.firstDescendant(ofType: NoteNSTextView.self) else { return false }
        // Up to date before it can be typed in; the window says that it is on screen only later
        editor.onShow()
        window.makeFirstResponder(editor)
        NSAccessibility.post(element: editor, notification: .focusedUIElementChanged)
        return true
    }
}

extension NSView {
    func firstDescendant<T: NSView>(ofType type: T.Type) -> T? {
        if let match = self as? T { return match }
        for subview in subviews {
            if let match = subview.firstDescendant(ofType: type) { return match }
        }
        return nil
    }
}
