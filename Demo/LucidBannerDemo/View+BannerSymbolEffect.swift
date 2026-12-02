//
//  View+BannerSymbolEffect.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  `LucidBannerAnimationStyle` is only a declarative value: the library does
//  not animate anything by itself. Banner content decides how to render it.
//  This helper maps each style to an SF Symbols effect, falling back on
//  older iOS versions where an effect is not available.
//

import SwiftUI
import LucidBanner

extension View {

    /// Applies the SF Symbols effect matching a LucidBanner animation style.
    @ViewBuilder
    func bannerSymbolEffect(_ style: LucidBanner.LucidBannerAnimationStyle) -> some View {
        switch style {
        case .none:
            self

        // Available since iOS 17.
        case .pulse:
            self.symbolEffect(.pulse)
        case .pulsebyLayer:
            self.symbolEffect(.pulse.byLayer)
        case .variableColor:
            self.symbolEffect(.variableColor.iterative)
        case .scale:
            self.symbolEffect(.scale.up)
        case .scaleUpbyLayer:
            self.symbolEffect(.scale.up.byLayer)

        // Available since iOS 18; pulse on iOS 17.
        case .rotate, .breathe, .bounce, .wiggle:
            if #available(iOS 18, *) {
                switch style {
                case .rotate:
                    self.symbolEffect(.rotate, options: .repeat(.continuous))
                case .breathe:
                    self.symbolEffect(.breathe, options: .repeat(.continuous))
                case .bounce:
                    self.symbolEffect(.bounce, options: .repeat(.continuous))
                default:
                    self.symbolEffect(.wiggle, options: .repeat(.continuous))
                }
            } else {
                self.symbolEffect(.pulse)
            }

        // Available since iOS 26; static on older versions.
        case .drawOn:
            if #available(iOS 26, *) {
                self.symbolEffect(.drawOn)
            } else {
                self
            }
        }
    }
}
