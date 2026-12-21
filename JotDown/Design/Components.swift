//
//  Components.swift
//  JotDown
//

import SwiftUI
import KeyboardShortcuts

// MARK: - Buttons
/// The yellow Send button
struct SendButton: View {
    enum Phase { case idle, sending, sent }

    let phase: Phase
    /// Disabled when there is nothing to send or a send is under way. ⌘S belongs to the Note menu, which
    /// stays live so the editor can still say "Nothing to save"
    let isEnabled: Bool
    let action: () -> Void

    /// As tall as the destination pill beside it
    static let height: CGFloat = 32
    static let shortcutSymbols = "⌘S"

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                switch phase {
                case .idle:
                    Image(systemName: "arrow.up").font(.system(size: 12, weight: .bold))
                    Text("Send")
                    Text(Self.shortcutSymbols)
                        .accessibilityHidden(true)
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Theme.onYellow.opacity(0.12), in: Capsule())
                        .padding(.trailing, -7)
                case .sending:
                    ProgressView().controlSize(.small).scaleEffect(0.8).frame(width: 14, height: 14)
                    Text("Sending…")
                case .sent:
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .bold))
                    Text("Sent")
                }
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.onYellow)
            .padding(.horizontal, 4)
            .frame(maxHeight: .infinity)
        }
        .tint(Theme.yellow)
        .buttonBorderShape(.capsule)
        .prominentGlassButtonStyle()
        .frame(height: Self.height)
        .disabled(!isEnabled)
        .accessibilityLabel(Self.accessibilityLabel(for: phase))
        .accessibilityHint(phase == .idle ? AccessibilityText.shortcutHint(Self.shortcutSymbols) : "")
    }
}

extension SendButton {
    static func accessibilityLabel(for phase: Phase) -> String {
        switch phase {
        case .idle: "Send"
        case .sending: "Sending"
        case .sent: "Sent"
        }
    }
}

/// A small rounded button used in rows and banners
struct PillButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .medium))
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background(Theme.controlFill, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08)))
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.45)
    }
}

/// A round icon button inside a glass group
struct IconPillButton: View {
    let systemImage: String
    let label: String
    /// nil for a plain button, the state for one which switches something on and off
    var isOn: Bool?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .medium))
                .frame(width: 26, height: 26)
                .background(isOn == true ? Theme.yellow.opacity(0.3) : .clear, in: Circle())
                .frame(width: 30, height: 30)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .help(label)
        .accessibilityValue(isOn.map { AccessibilityText.pinValue(isPinned: $0) } ?? "")
    }
}

// MARK: - Controls
/// Two or more choices in a capsule. VoiceOver sees a labelled group of buttons, each one named with the
/// setting it belongs to, so the control is found and understood even when the group itself is skipped
struct SegmentedPill<Value: Hashable>: View {
    let label: String
    @Binding var selection: Value
    let options: [(title: String, value: Value)]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                let isSelected = option.value == selection
                Button { selection = option.value } label: {
                    Text(option.title)
                        .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                        .padding(.horizontal, 12)
                        .frame(height: 24)
                        .background(isSelected ? Theme.controlFill : .clear, in: Capsule())
                        .shadow(color: .black.opacity(isSelected ? 0.15 : 0), radius: 1.5, y: 1)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Self.accessibilityLabel(setting: label, option: option.title))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Color.primary.opacity(0.06), in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    /// "Popup background, Solid": the setting first, so one button alone says what it changes
    static func accessibilityLabel(setting: String, option: String) -> String {
        "\(setting), \(option)"
    }
}

struct StatusBadge: View {
    enum Tone { case good, neutral, warning }

    let title: String
    var tone: Tone = .good

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: tone == .good ? "checkmark" : "circle.dashed")
                .font(.system(size: 9, weight: .heavy))
            Text(title).font(.system(size: 11.5, weight: .semibold))
        }
        .foregroundStyle(color)
        .padding(.horizontal, 9)
        .frame(height: 22)
        .background(color.opacity(0.16), in: Capsule())
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
    }

    private var color: Color {
        switch tone {
        case .good: Theme.statusGreen
        case .neutral: Theme.secondaryText
        case .warning: Theme.statusOrange
        }
    }
}

/// A shortcut drawn as separate keys
struct KeyCaps: View {
    let shortcut: KeyboardShortcuts.Shortcut?

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array((shortcut?.description ?? "").enumerated()), id: \.offset) { _, character in
                Text(String(character))
                    .font(.system(size: 12, weight: .semibold))
                    .frame(minWidth: 24, minHeight: 24)
                    .padding(.horizontal, 2)
                    .background(Theme.controlFill, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Color.primary.opacity(0.08)))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(AccessibilityText.spoken(shortcut: shortcut))
    }
}

// MARK: - Icons
/// A small rounded square holding a symbol
struct AppTile: View {
    var systemImage = "note.text"
    var fill: AnyShapeStyle = AnyShapeStyle(Theme.yellow)
    var foreground: Color = Theme.onYellowTile
    var size: CGFloat = 22

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.58, weight: .semibold))
            .foregroundStyle(foreground)
            .frame(width: size, height: size)
            .background(fill, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous).strokeBorder(.white.opacity(0.35), lineWidth: 0.5))
            .accessibilityHidden(true)
    }
}

// MARK: - Settings rows
struct SettingsGroup<Content: View>: View {
    var title: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            if let title {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.leading, 14)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(spacing: 0) { content }
                .background(Theme.groupFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}

struct SettingsRow<Trailing: View>: View {
    let title: String
    var detail: String?
    var showsDivider = true
    @ViewBuilder var trailing: Trailing

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 13))
                    if let detail {
                        // Said as the hint of the control it explains, not as a stop of its own
                        Text(detail)
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityHidden(true)
                    }
                }
                Spacer(minLength: 8)
                trailing
                    .accessibilityHint(detail ?? "")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(minHeight: 44)
            if showsDivider {
                Rectangle().fill(Theme.separator).frame(height: 1).padding(.horizontal, 14)
            }
        }
    }
}
