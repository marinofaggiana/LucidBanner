//
//  LucidBannerPhase.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  Lifecycle phase of the banner currently owned by a LucidBanner instance.
//
//  A single enum replaces a set of independent boolean flags, so that
//  impossible combinations (e.g. presenting and dismissing at once)
//  cannot be represented.
//
//  Transitions:
//
//      idle ──show──▶ presenting ──animation done──▶ visible
//        ▲                │                            │
//        │                └──────dismiss──────┐        │ dismiss
//        │                                    ▼        ▼
//        └─────────────teardown──────────── dismissing ◀┘
//
//  A dismiss requested while `presenting` is deferred until the
//  presentation animation completes.
//

/// Lifecycle phase of the active banner.
enum LucidBannerPhase: Equatable, Sendable {

    /// No banner window exists. The next queued request may be presented.
    case idle

    /// The banner window exists and the presentation animation is running.
    case presenting

    /// The banner is fully on screen and interactive.
    case visible

    /// The dismissal animation is running; teardown follows.
    case dismissing

    /// Whether a banner occupies the scene (any phase except `idle`).
    var isBusy: Bool {
        self != .idle
    }

    /// Whether an animation is running, during which layout passes are deferred.
    var isTransitioning: Bool {
        self == .presenting || self == .dismissing
    }
}
