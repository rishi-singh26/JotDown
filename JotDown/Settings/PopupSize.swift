//
//  PopupSize.swift
//  JotDown
//

import CoreGraphics

/// How wide the menu bar popup is, in the three steps the settings offer
enum PopupWidth: String, CaseIterable, Identifiable {
    case compact, regular, wide

    var id: String { rawValue }

    var points: CGFloat {
        switch self {
        case .compact: 480
        case .regular: CGFloat(AppConstants.width)
        case .wide: 760
        }
    }
}

/// How tall the menu bar popup is, in the three steps the settings offer
enum PopupHeight: String, CaseIterable, Identifiable {
    case short, regular, tall

    var id: String { rawValue }

    var points: CGFloat {
        switch self {
        case .short: 360
        case .regular: CGFloat(AppConstants.height)
        case .tall: 580
        }
    }
}

/// The size the user chose for the menu bar popup
struct PopupSize: Equatable {
    var width: PopupWidth
    var height: PopupHeight

    /// What the popup has always been
    static let standard = PopupSize(width: .regular, height: .regular)

    var isStandard: Bool { self == .standard }

    var size: CGSize { CGSize(width: width.points, height: height.points) }

    /// For example "600 × 450 pt"
    var label: String { "\(Int(width.points)) × \(Int(height.points)) pt" }

    /// Space kept free beside the popup, and above and below it for the menu bar gap and the arrow
    static let horizontalMargin: CGFloat = 24
    static let verticalMargin: CGFloat = 32

    /// The size made smaller when the screen cannot hold it, but never smaller than the editor can lay out
    static func fitted(_ size: CGSize, in visibleFrame: CGRect) -> CGSize {
        CGSize(
            width: max(CGFloat(AppConstants.minWidth), min(size.width, visibleFrame.width - 2 * horizontalMargin)),
            height: max(CGFloat(AppConstants.minHeight), min(size.height, visibleFrame.height - verticalMargin))
        )
    }
}
