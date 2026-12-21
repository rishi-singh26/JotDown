//
//  EditorBanner.swift
//  JotDown
//

import SwiftUI

/// Something above the status bar which needs the user's attention
struct EditorBanner: Identifiable {
    enum Kind { case error, warning, confirm }

    /// A new one makes the banner take the VoiceOver focus again
    var id = UUID()
    let kind: Kind
    let title: String
    let detail: String
    let actionTitle: String
    let action: () -> Void
    var secondaryTitle: String?
    var secondaryAction: (() -> Void)?
    /// The outcome which led to the banner, such as "Save failed", said before its title
    var spokenPrefix: String?

    /// The button VoiceOver lands on when the banner appears: the safe one of a question, not "Clear"
    var firstButtonTitle: String { secondaryTitle ?? actionTitle }
    var hasSecondary: Bool { secondaryTitle != nil && secondaryAction != nil }
}

struct EditorBannerView: View {
    let banner: EditorBanner
    private enum BannerButton { case secondary, primary }
    @AccessibilityFocusState private var focusedButton: BannerButton?

    private var tint: Color {
        switch banner.kind {
        case .error: Theme.statusRed
        case .warning: Theme.statusOrange
        case .confirm: Color.primary
        }
    }

    private var symbol: String {
        switch banner.kind {
        case .error: "exclamationmark.triangle"
        case .warning: "lock"
        case .confirm: "trash"
        }
    }

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(banner.title).font(.system(size: 12, weight: .semibold))
                Text(banner.detail)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondaryText)
            }
            .accessibilityElement(children: .combine)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let secondary = banner.secondaryTitle, let secondaryAction = banner.secondaryAction {
                Button(secondary, action: secondaryAction)
                    .buttonStyle(PillButtonStyle())
                    .accessibilityFocused($focusedButton, equals: .secondary)
                    .accessibilityLabel(AccessibilityText.firstButtonLabel(banner: banner, title: secondary))
            }
            Button(banner.actionTitle, action: banner.action)
                .buttonStyle(PillButtonStyle())
                .accessibilityFocused($focusedButton, equals: .primary)
                .accessibilityLabel(banner.hasSecondary
                    ? banner.actionTitle
                    : AccessibilityText.firstButtonLabel(banner: banner, title: banner.actionTitle))
        }
        .padding(.vertical, 9)
        .padding(.leading, 11)
        .padding(.trailing, 10)
        .background(tint.opacity(0.11), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .contain)
        // Focus stays in the editor otherwise, and its text area keeps the VoiceOver cursor inside it,
        // so the banner's buttons could not be reached
        .onAppear { moveFocusToButtons() }
        .onChange(of: banner.id) { _, _ in moveFocusToButtons() }
    }

    private func moveFocusToButtons() {
        focusedButton = nil
        DispatchQueue.main.async { focusedButton = banner.hasSecondary ? .secondary : .primary }
    }
}
