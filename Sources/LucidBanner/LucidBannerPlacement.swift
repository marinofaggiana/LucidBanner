//
//  LucidBannerPlacement.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  Pure geometry solver that picks a free spot for a compact banner
//  (for example the minimized pill) given the window bounds, the safe
//  area and a list of obstacle rectangles to avoid.
//
//  The solver has no UIKit dependency, so it is deterministic and
//  unit-testable. Obstacles are collected separately by
//  `LucidBannerObstacles`.
//
//  Algorithm:
//  1. Each anchor (bottom/top × leading/center/trailing) yields a
//     candidate rect inside the safe area, inset by `margin`.
//  2. If the candidate touches an obstacle (inflated by `spacing`),
//     it slides vertically away from the edge (up for bottom anchors,
//     down for top anchors) until it is clear, e.g. above a tab bar.
//     The slide is capped at `maxShiftFraction` of the usable height,
//     so a tall side toolbar rejects the anchor instead of pushing the
//     banner to the middle of the screen.
//  3. The previous anchor is kept while it is still free (hysteresis);
//     otherwise the first free anchor in preference order wins.
//  4. If no anchor is free, the one with the smallest overlap wins.
//

import CoreGraphics

/// Describes how a compact banner should be placed automatically,
/// avoiding obstacles such as tab bars, toolbars and floating buttons.
public struct LucidBannerPlacement: Sendable, Equatable {

    /// Candidate positions, relative to the safe area.
    public enum Anchor: String, Sendable, CaseIterable {
        case bottomLeading
        case bottomCenter
        case bottomTrailing
        case topLeading
        case topCenter
        case topTrailing

        var isBottom: Bool {
            switch self {
            case .bottomLeading, .bottomCenter, .bottomTrailing: return true
            case .topLeading, .topCenter, .topTrailing: return false
            }
        }
    }

    /// Outcome of a placement resolution. All values are in the
    /// coordinate space of the `bounds` passed to `resolve`.
    public struct Resolution: Sendable, Equatable {
        /// The anchor that was chosen.
        public let anchor: Anchor
        /// The banner frame at the chosen position.
        public let frame: CGRect
        /// `true` when the frame does not touch any obstacle.
        public let isFree: Bool

        /// Center of `frame`, ready for `LucidBanner.move(toX:y:)`.
        public var center: CGPoint {
            CGPoint(x: frame.midX, y: frame.midY)
        }
    }

    /// Anchors to try, in order of preference.
    public var anchors: [Anchor]
    /// Distance from the safe area edges.
    public var margin: CGFloat
    /// Minimum distance kept from every obstacle.
    public var spacing: CGFloat
    /// Maximum vertical slide, as a fraction of the usable height.
    public var maxShiftFraction: CGFloat
    /// Size used when the banner size cannot be measured.
    public var fallbackSize: CGSize

    public init(
        anchors: [Anchor] = [.bottomCenter, .bottomLeading, .bottomTrailing,
                             .topCenter, .topLeading, .topTrailing],
        margin: CGFloat = 16,
        spacing: CGFloat = 8,
        maxShiftFraction: CGFloat = 0.25,
        fallbackSize: CGSize = CGSize(width: 120, height: 44)
    ) {
        self.anchors = anchors.isEmpty ? Anchor.allCases : anchors
        self.margin = max(0, margin)
        self.spacing = max(0, spacing)
        self.maxShiftFraction = min(max(0, maxShiftFraction), 1)
        self.fallbackSize = fallbackSize
    }

    /// Default automatic placement: bottom first, then top.
    public static let automatic = LucidBannerPlacement()

    // MARK: - Solver

    /// Picks the best position for a banner of `bannerSize`.
    ///
    /// - Parameters:
    ///   - bannerSize: Size of the banner. Zero sizes fall back to `fallbackSize`.
    ///   - safeFrame: Usable area (window bounds minus safe area insets).
    ///   - obstacles: Rectangles to avoid, in the same coordinate space.
    ///   - previous: Anchor chosen last time, kept while still free.
    public func resolve(
        bannerSize: CGSize,
        safeFrame: CGRect,
        obstacles: [CGRect],
        previous: Anchor? = nil
    ) -> Resolution {
        let area = safeFrame.insetBy(dx: margin, dy: margin).standardized
        let usable = area.isEmpty ? safeFrame.standardized : area

        var size = bannerSize
        if size.width <= 0 || size.height <= 0 { size = fallbackSize }
        size.width = min(size.width, usable.width)
        size.height = min(size.height, usable.height)

        let blockers = obstacles
            .filter { !$0.isNull && !$0.isEmpty && !$0.isInfinite }
            .map { $0.insetBy(dx: -spacing, dy: -spacing) }

        let maxShift = usable.height * maxShiftFraction

        var candidates: [(anchor: Anchor, frame: CGRect, isFree: Bool, overlap: CGFloat)] = []
        for anchor in anchors {
            let base = baseFrame(for: anchor, size: size, in: usable)
            let slid = slide(base, anchor: anchor, blockers: blockers, in: usable, maxShift: maxShift)
            if let slid {
                candidates.append((anchor, slid, true, 0))
            } else {
                candidates.append((anchor, base, false, overlapArea(base, blockers)))
            }
        }

        if let previous, let kept = candidates.first(where: { $0.anchor == previous && $0.isFree }) {
            return Resolution(anchor: kept.anchor, frame: kept.frame, isFree: true)
        }
        if let free = candidates.first(where: { $0.isFree }) {
            return Resolution(anchor: free.anchor, frame: free.frame, isFree: true)
        }
        // Nothing free: least overlap wins; ties keep preference order.
        let best = candidates.enumerated().min { lhs, rhs in
            lhs.element.overlap == rhs.element.overlap
                ? lhs.offset < rhs.offset
                : lhs.element.overlap < rhs.element.overlap
        }!.element
        return Resolution(anchor: best.anchor, frame: best.frame, isFree: false)
    }

    // MARK: - Helpers

    private func baseFrame(for anchor: Anchor, size: CGSize, in area: CGRect) -> CGRect {
        let x: CGFloat
        switch anchor {
        case .bottomLeading, .topLeading:
            x = area.minX
        case .bottomCenter, .topCenter:
            x = area.midX - size.width / 2
        case .bottomTrailing, .topTrailing:
            x = area.maxX - size.width
        }
        let y = anchor.isBottom ? area.maxY - size.height : area.minY
        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }

    /// Slides `frame` away from its edge until it no longer intersects
    /// any blocker. Returns `nil` if that is not possible within limits.
    private func slide(
        _ frame: CGRect,
        anchor: Anchor,
        blockers: [CGRect],
        in area: CGRect,
        maxShift: CGFloat
    ) -> CGRect? {
        // Keeps the slid rect strictly clear of the blocker edge.
        let epsilon: CGFloat = 0.5
        var rect = frame
        // Each pass clears at least one blocker, so blockers.count + 1 passes suffice.
        for _ in 0...blockers.count {
            let hits = blockers.filter { $0.intersects(rect) }
            if hits.isEmpty { return rect }

            if anchor.isBottom {
                let limit = hits.map(\.minY).min()!
                rect.origin.y = limit - rect.height - epsilon
            } else {
                let limit = hits.map(\.maxY).max()!
                rect.origin.y = limit + epsilon
            }

            let shift = abs(rect.origin.y - frame.origin.y)
            guard shift <= maxShift,
                  rect.minY >= area.minY - 0.5,
                  rect.maxY <= area.maxY + 0.5
            else { return nil }
        }
        return nil
    }

    private func overlapArea(_ rect: CGRect, _ blockers: [CGRect]) -> CGFloat {
        blockers.reduce(0) { total, blocker in
            let i = rect.intersection(blocker)
            return i.isNull ? total : total + i.width * i.height
        }
    }
}
