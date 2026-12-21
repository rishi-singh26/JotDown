//
//  EditorPane.swift
//  JotDown
//

import SwiftUI


/// The size of the menu bar popup, how the toolbar looks, how the editor's text looks, and the backgrounds of the popup and the window
struct EditorPane: View {
    @ObservedObject var settings: SettingsStore

    /// The sizes the slider and the stepper choose from, a point at a time
    static let fontRange = 10.0...30.0
    static let fontStep = 1.0

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            PopupSizePicker(settings: settings)
            editor
            toolbar
            appearance
        }
    }

    // MARK: - Editor
    private var editor: some View {
        SettingsGroup(title: "Editor") {
            SettingsRow(title: "Text size") {
                HStack(spacing: 10) {
                    Text("A").font(.system(size: 11)).accessibilityHidden(true)
                    Slider(value: $settings.fontSize, in: Self.fontRange, step: Self.fontStep)
                        .frame(width: 180)
                        .accessibilityLabel("Text size")
                        .accessibilityValue(AccessibilityText.sliderValue(points: settings.fontSize))
                    Text("A").font(.system(size: 16)).accessibilityHidden(true)
                    Text("\(Int(settings.fontSize))")
                        .font(.system(size: 13))
                        .monospacedDigit()
                        .frame(width: 22, alignment: .trailing)
                        .accessibilityHidden(true)
                    // The slider already adjusts with the arrow keys; a second control would only repeat it
                    Stepper("Text size", value: $settings.fontSize, in: Self.fontRange, step: Self.fontStep)
                        .labelsHidden()
                        .accessibilityHidden(true)
                }
            }
            SettingsRow(title: "Font") {
                SegmentedPill(label: "Font", selection: $settings.monospaced, options: [("System", false), ("Monospaced", true)])
            }
            Text("\(Text("Preview").fontWeight(.semibold)) · Everything we hear is an opinion, not a fact.")
                .font(settings.monospaced ? .system(size: settings.fontSize, design: .monospaced) : .system(size: settings.fontSize))
                .lineSpacing(settings.fontSize * 0.2)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.controlFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.primary.opacity(0.06)))
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 12)
                .accessibilityLabel("Preview of the editor text")
        }
    }

    // MARK: - Toolbar
    private var toolbar: some View {
        SettingsGroup(title: "Toolbar") {
            SettingsRow(title: "Destination picker in the popup") {
                Toggle("Destination picker in the popup", isOn: $settings.showsDestinationInPopup)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
            SettingsRow(title: "Destination picker in the window", showsDivider: false) {
                Toggle("Destination picker in the window", isOn: $settings.showsDestinationInWindow)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
        }
    }

    // MARK: - Appearance
    private var appearance: some View {
        SettingsGroup(title: "Appearance") {
            SettingsRow(title: "Popup background") {
                SegmentedPill(label: "Popup background", selection: $settings.isPopupTranslucent, options: [("Solid", false), ("Glass", true)])
            }
            SettingsRow(title: "Window background", showsDivider: false) {
                SegmentedPill(label: "Window background", selection: $settings.isWindowTranslucent, options: [("Solid", false), ("Glass", true)])
            }
        }
    }
}
