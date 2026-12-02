//
//  LayoutOption.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//

import SwiftUI
import LucidBanner

/// Picker-friendly wrapper of `LucidBanner.HorizontalLayout` (which has associated values).
enum LayoutOption: String, CaseIterable, Identifiable {
    case stretch
    case centered
    case leading
    case trailing

    var id: Self { self }

    var title: String {
        rawValue.capitalized
    }

    /// Whether the layout uses a fixed width (otherwise it uses margins).
    var usesWidth: Bool {
        self != .stretch
    }

    func layout(width: CGFloat, margin: CGFloat) -> LucidBanner.HorizontalLayout {
        switch self {
        case .stretch: .stretch(margins: margin)
        case .centered: .centered(width: width)
        case .leading: .leading(width: width, offset: margin)
        case .trailing: .trailing(width: width, offset: margin)
        }
    }
}
