//
//  NoteTextStyler.swift
//  JotDown
//

import AppKit

/// The look of a note: the first line is its title, as in Apple Notes
enum NoteTextStyler {
    static let titleScale: CGFloat = 1.2

    /// Where the title is, for text which may be empty
    struct TitleLayout: Equatable {
        /// The first paragraph, with its line break
        let paragraph: NSRange
        /// The end of the title text, before the line break
        let contentsEnd: Int
    }

    static func titleLayout(in string: NSString) -> TitleLayout {
        guard string.length > 0 else { return TitleLayout(paragraph: NSRange(location: 0, length: 0), contentsEnd: 0) }

        var contentsEnd = 0
        var paragraphEnd = 0
        string.getParagraphStart(nil, end: &paragraphEnd, contentsEnd: &contentsEnd, for: NSRange(location: 0, length: 0))
        return TitleLayout(paragraph: NSRange(location: 0, length: paragraphEnd), contentsEnd: contentsEnd)
    }

    /// What needs a new look after an edit. In the body only the new text does, however long its paragraph
    /// is. An edit of the title needs the paragraphs it touched and the next, because a line break there
    /// moves the end of the title.
    /// `edit` is the replaced text in the coordinates of the new text. Everything outside is still right
    static func dirtyRange(edit: NSRange, in string: NSString) -> NSRange {
        guard string.length > 0 else { return NSRange(location: 0, length: 0) }
        let start = min(max(edit.location, 0), string.length)
        let end = min(max(edit.location + edit.length, start), string.length)
        let touched = NSRange(location: start, length: end - start)
        let title = titleLayout(in: string)
        // Past the line break of the title, so all of this is body and the rest of it already looks right
        if title.paragraph.length > title.contentsEnd, start >= NSMaxRange(title.paragraph) {
            return touched.length > 0 ? string.rangeOfComposedCharacterSequences(for: touched) : touched
        }
        var dirty = string.paragraphRange(for: touched)
        if dirty.location == 0, NSMaxRange(dirty) < string.length {
            dirty = NSUnionRange(dirty, string.paragraphRange(for: NSRange(location: NSMaxRange(dirty), length: 0)))
        }
        return dirty
    }

    /// Whether text typed at the caret is part of the title
    static func isTitle(caret: Int, in layout: TitleLayout) -> Bool {
        caret <= layout.contentsEnd
    }

    static func bodyAttributes(size: CGFloat, monospaced: Bool) -> [NSAttributedString.Key: Any] {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = size * 0.2
        return [
            .font: font(size: size, monospaced: monospaced, weight: .regular),
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: style
        ]
    }

    static func titleAttributes(size: CGFloat, monospaced: Bool) -> [NSAttributedString.Key: Any] {
        let titleSize = (size * titleScale).rounded()
        let style = NSMutableParagraphStyle()
        style.lineSpacing = size * 0.2
        style.paragraphSpacing = 4
        return [
            .font: font(size: titleSize, monospaced: monospaced, weight: .semibold),
            .foregroundColor: NSColor.labelColor,
            .kern: -0.01 * titleSize,
            .paragraphStyle: style
        ]
    }

    private static func font(size: CGFloat, monospaced: Bool, weight: NSFont.Weight) -> NSFont {
        monospaced
            ? .monospacedSystemFont(ofSize: size, weight: weight)
            : .systemFont(ofSize: size, weight: weight)
    }
}
