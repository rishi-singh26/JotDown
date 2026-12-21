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
        coordinator.isUpdating = true
        textView.string = text
        textView.setSelectedRange(NSRange(location: (text as NSString).length, length: 0))
        coordinator.restyle(textView)
        coordinator.isUpdating = false
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        let coordinator = context.coordinator
        coordinator.parent = self
        applyTopInset(to: scrollView)
        Self.configureAccessibility(of: textView, placeholder: placeholder)

        // The other editor (popup or window) may have changed the draft, or a save has cleared it
        if textView.string != text, !textView.hasMarkedText() {
            coordinator.isUpdating = true
            let caret = textView.selectedRange().location
            textView.string = text
            textView.setSelectedRange(NSRange(location: min(caret, (text as NSString).length), length: 0))
            // Undo steps of the old text no longer fit
            textView.undoManager?.removeAllActions()
            coordinator.restyle(textView)
            coordinator.isUpdating = false
        } else if coordinator.appliedStyle != Coordinator.Style(size: fontSize, monospaced: monospaced) {
            coordinator.restyle(textView)
        }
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

        init(_ parent: NoteTextView) {
            self.parent = parent
        }

        func textView(_ textView: NSTextView, shouldChangeTextIn affectedCharRange: NSRange, replacementString: String?) -> Bool {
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
            if parent.text != textView.string {
                parent.text = textView.string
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
            let layout = NoteTextStyler.titleLayout(in: textView.string)

            var range = NSRange(location: 0, length: storage.length)
            // A style change touches everything; so does an edit which cannot be placed in the text
            if let edit, appliedStyle == style, edit.location <= storage.length {
                range = NoteTextStyler.dirtyRange(edit: edit, in: textView.string)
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
            guard let style = appliedStyle else { return }
            let layout = NoteTextStyler.titleLayout(in: textView.string)
            let caret = textView.selectedRange().location
            textView.typingAttributes = NoteTextStyler.isTitle(caret: caret, in: layout)
                ? NoteTextStyler.titleAttributes(size: style.size, monospaced: style.monospaced)
                : NoteTextStyler.bodyAttributes(size: style.size, monospaced: style.monospaced)
        }
    }
}

/// Takes the keyboard focus every time it is shown, as the popover reuses it
final class NoteNSTextView: NSTextView {
    private var hasScrolledToEnd = false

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
        let length = (string as NSString).length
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
        guard window != nil else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, let window = self.window else { return }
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
    /// Puts the keyboard and the VoiceOver cursor back in the editor, for example after a banner closed
    /// and took the button which had them. Returns whether there was an editor
    @discardableResult
    static func focusEditor(in window: NSWindow?) -> Bool {
        guard let window, let editor = window.contentView?.firstDescendant(ofType: NoteNSTextView.self) else { return false }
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
