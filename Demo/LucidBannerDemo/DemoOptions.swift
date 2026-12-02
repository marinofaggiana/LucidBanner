//
//  DemoOptions.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  Named lists of LucidBanner values, used by pickers and scenarios.
//  LucidBanner's enums are not `CaseIterable`, so the demo lists them here.
//

import SwiftUI
import LucidBanner

enum DemoOptions {

    static let animations: [(name: String, style: LucidBanner.LucidBannerAnimationStyle)] = [
        ("None", .none),
        ("Pulse", .pulse),
        ("Pulse by layer", .pulsebyLayer),
        ("Variable color", .variableColor),
        ("Scale", .scale),
        ("Scale up by layer", .scaleUpbyLayer),
        ("Bounce (iOS 18)", .bounce),
        ("Breathe (iOS 18)", .breathe),
        ("Rotate (iOS 18)", .rotate),
        ("Wiggle (iOS 18)", .wiggle),
        ("Draw on (iOS 26)", .drawOn)
    ]

    static let positions: [(name: String, position: LucidBanner.VerticalPosition)] = [
        ("Top", .top),
        ("Center", .center),
        ("Bottom", .bottom)
    ]

    static let presentationStyles: [(name: String, style: LucidBanner.PresentationStyle)] = [
        ("Automatic", .automatic),
        ("Slide", .slide),
        ("Scale", .scale),
        ("Fade", .fade)
    ]

    static let policies: [(name: String, policy: LucidBanner.ShowPolicy)] = [
        ("Enqueue", .enqueue),
        ("Replace", .replace),
        ("Drop", .drop)
    ]

    static let symbols = [
        "sparkles",
        "bell.fill",
        "arrow.up.circle.fill",
        "arrow.down.circle.fill",
        "checkmark.circle.fill",
        "xmark.octagon.fill",
        "exclamationmark.triangle.fill",
        "wifi.slash",
        "arrow.triangle.2.circlepath",
        "pencil.and.scribble"
    ]
}
