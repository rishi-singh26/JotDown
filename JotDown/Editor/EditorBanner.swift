//
//  EditorBanner.swift
//  JotDown
//

import SwiftUI

/// Something above the status bar which needs the user's attention
struct EditorBanner: Identifiable {
    enum Kind { case error, warning, confirm }

    let id = UUID()
    let kind: Kind
    let title: String
    let detail: String
    let actionTitle: String
    let action: () -> Void
    var secondaryTitle: String?
    var secondaryAction: (() -> Void)?
}

struct EditorBannerView: View {
    let banner: EditorBanner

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
                Button(secondary, action: secondaryAction).buttonStyle(PillButtonStyle())
            }
            Button(banner.actionTitle, action: banner.action).buttonStyle(PillButtonStyle())
        }
        .padding(.vertical, 9)
        .padding(.leading, 11)
        .padding(.trailing, 10)
        .background(tint.opacity(0.11), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .contain)
    }
}
