//
//  PopupSizePicker.swift
//  JotDown
//

import SwiftUI

/// Nine screens to choose the menu bar popup's size from, the popup drawn in the corner of each
struct PopupSizePicker: View {
    @ObservedObject var settings: SettingsStore

    /// The screen the tiles are drawn for, which sets how big the popup looks on them
    static let referenceScreen = CGSize(width: 1440, height: 900)
    private static let tile = CGSize(width: 58, height: 38)

    var body: some View {
        SettingsGroup(title: "Menu bar popup size") {
            VStack(spacing: 0) {
                Grid(horizontalSpacing: 14, verticalSpacing: 10) {
                    ForEach(PopupHeight.allCases) { height in
                        GridRow {
                            ForEach(PopupWidth.allCases) { width in
                                tileButton(PopupSize(width: width, height: height))
                            }
                        }
                    }
                }
                .padding(16)
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Menu bar popup size")

                Rectangle().fill(Theme.separator).frame(height: 1).padding(.horizontal, 16)

                HStack {
                    Text(settings.popupSize.label)
                        .font(.system(size: 13, weight: .semibold))
                        .monospacedDigit()
                        .accessibilityLabel("Current size, \(Int(settings.popupSize.width.points)) by \(Int(settings.popupSize.height.points)) points")
                    Spacer()
                    Button("Reset to Default") { settings.resetPopupSize() }
                        .buttonStyle(PillButtonStyle())
                        .disabled(settings.popupSize.isStandard)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
        }
    }

    private func tileButton(_ choice: PopupSize) -> some View {
        let isSelected = settings.popupSize == choice
        return Button { settings.popupSize = choice } label: {
            tile(of: choice, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(AccessibilityText.popupSize(
            width: choice.width.rawValue, height: choice.height.rawValue,
            widthPoints: Int(choice.width.points), heightPoints: Int(choice.height.points)
        ))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func tile(of choice: PopupSize, isSelected: Bool) -> some View {
        let popup = Self.popupFrame(for: choice)
        return ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isSelected ? Theme.yellow.opacity(0.2) : .clear)
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isSelected ? Theme.yellow : .clear, lineWidth: 1.5)
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(Color.primary.opacity(isSelected ? 0.7 : 0.5), lineWidth: 1.5)
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(isSelected ? Theme.yellow : Color.primary.opacity(0.35))
                    .frame(width: popup.width, height: popup.height)
                    .padding(3)
            }
            .frame(width: Self.tile.width, height: Self.tile.height)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 76)
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    /// How big the popup is drawn on a tile: the same share of it as the popup is of the reference screen
    static func popupFrame(for choice: PopupSize) -> CGSize {
        CGSize(
            width: (tile.width - 6) * choice.width.points / referenceScreen.width,
            height: (tile.height - 6) * choice.height.points / referenceScreen.height
        )
    }
}
