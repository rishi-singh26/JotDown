//
//  StatusBar.swift
//  JotDown
//

import SwiftUI

/// What happened, and how much was written
struct StatusBar: View {
    let status: StatusMessage
    let text: String
    var horizontalPadding: CGFloat = 16

    var body: some View {
        HStack(spacing: 7) {
            Circle().fill(status.color).frame(width: 6, height: 6).accessibilityHidden(true)
            Text(status.text)
                .fontWeight(.medium)
                .foregroundStyle(status.color)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 8)
            Text(NoteEditorModel.countSummary(of: text))
                .foregroundStyle(Theme.secondaryText)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        }
        .font(.system(size: 11.5))
        .padding(.horizontal, horizontalPadding)
        .frame(height: 34)
        .overlay(alignment: .top) { Rectangle().fill(Theme.separator).frame(height: 1) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(AccessibilityText.statusSummary(status: status.text, count: NoteEditorModel.countSummary(of: text)))
    }
}
