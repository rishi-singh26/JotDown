//
//  AppleNotesHTML.swift
//  JotDown
//

import Foundation

/// Turns plain text into the HTML Apple Notes expects for a note body
enum AppleNotesHTML {
    static func convert(_ text: String, useMonoSpaced: Bool) -> String {
        let paragraphs = text.components(separatedBy: .newlines)
        let htmlParagraphs = paragraphs.map { line -> String in
            let escapedLine = line
                .replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;")
                .replacingOccurrences(of: "\t", with: "&nbsp;&nbsp;&nbsp;&nbsp;")
            return useMonoSpaced ? "<p><code>\(escapedLine)</code></p>" : "<p>\(escapedLine)</p>"
        }
        return htmlParagraphs.joined()
    }
}
