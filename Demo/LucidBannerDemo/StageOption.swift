//
//  StageOption.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//

import SwiftUI
import LucidBanner

/// Picker-friendly wrapper of `LucidBanner.Stage` (which is not `Hashable`).
enum StageOption: String, CaseIterable, Identifiable {
    case none
    case info
    case success
    case warning
    case error

    var id: Self { self }

    var title: String {
        rawValue.capitalized
    }

    var stage: LucidBanner.Stage? {
        switch self {
        case .none: nil
        case .info: .info
        case .success: .success
        case .warning: .warning
        case .error: .error
        }
    }

    /// Icon color used by the demo for this stage.
    var color: Color {
        switch self {
        case .none: .accentColor
        case .info: .blue
        case .success: .green
        case .warning: .orange
        case .error: .red
        }
    }
}
