//
//  LucidBannerPlacementTests.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//

import Testing
import CoreGraphics
@testable import LucidBanner

@Suite("LucidBannerPlacement")
struct LucidBannerPlacementTests {

    /// iPhone-like portrait window: 390 × 844, safe area 47 top / 34 bottom.
    let safe = CGRect(x: 0, y: 47, width: 390, height: 844 - 47 - 34)
    let pill = CGSize(width: 120, height: 44)
    let placement = LucidBannerPlacement.automatic

    @Test("With no obstacles the first preferred anchor wins")
    func noObstacles() {
        let r = placement.resolve(bannerSize: pill, safeFrame: safe, obstacles: [])

        #expect(r.anchor == .bottomCenter)
        #expect(r.isFree)
        #expect(r.frame.maxY == safe.maxY - placement.margin)
        #expect(r.center.x == safe.midX)
    }

    @Test("A tab bar pushes the pill just above it")
    func slidesAboveTabBar() {
        let tabBar = CGRect(x: 0, y: 844 - 34 - 49, width: 390, height: 49 + 34)
        let r = placement.resolve(bannerSize: pill, safeFrame: safe, obstacles: [tabBar])

        #expect(r.anchor == .bottomCenter)
        #expect(r.isFree)
        #expect(r.frame.maxY < tabBar.minY - placement.spacing)
        #expect(!r.frame.intersects(tabBar))
    }

    @Test("A centered obstacle moves the pill to another bottom corner")
    func avoidsCenteredObstacle() {
        // Something centered and tall enough that sliding up exceeds the cap.
        let big = CGRect(x: 150, y: 500, width: 90, height: 344)
        let r = placement.resolve(bannerSize: pill, safeFrame: safe, obstacles: [big])

        #expect(r.isFree)
        #expect(r.anchor == .bottomLeading || r.anchor == .bottomTrailing)
        #expect(!r.frame.intersects(big))
    }

    @Test("A tall side toolbar rejects the trailing anchor instead of pushing the pill up")
    func tallSideToolbar() {
        let toolbar = CGRect(x: 330, y: 400, width: 52, height: 400)
        let only = LucidBannerPlacement(anchors: [.bottomTrailing, .bottomLeading])
        let r = only.resolve(bannerSize: pill, safeFrame: safe, obstacles: [toolbar])

        #expect(r.anchor == .bottomLeading)
        #expect(r.isFree)
    }

    @Test("Top anchors slide below a navigation bar")
    func belowNavigationBar() {
        let navBar = CGRect(x: 0, y: 47, width: 390, height: 44)
        let topOnly = LucidBannerPlacement(anchors: [.topCenter])
        let r = topOnly.resolve(bannerSize: pill, safeFrame: safe, obstacles: [navBar])

        #expect(r.isFree)
        #expect(r.frame.minY > navBar.maxY + topOnly.spacing)
    }

    @Test("The previous anchor is kept while it is still free")
    func hysteresis() {
        let r = placement.resolve(bannerSize: pill, safeFrame: safe, obstacles: [], previous: .topTrailing)

        #expect(r.anchor == .topTrailing)
    }

    @Test("A blocked previous anchor is abandoned")
    func hysteresisReleased() {
        let blocker = CGRect(x: 200, y: 40, width: 190, height: 400)
        let r = placement.resolve(bannerSize: pill, safeFrame: safe, obstacles: [blocker], previous: .topTrailing)

        #expect(r.anchor != .topTrailing)
        #expect(r.isFree)
    }

    @Test("When nothing is free, the least overlapping anchor is returned")
    func nothingFree() {
        let everything = safe.insetBy(dx: -10, dy: -10)
        let r = placement.resolve(bannerSize: pill, safeFrame: safe, obstacles: [everything])

        #expect(!r.isFree)
        #expect(placement.anchors.contains(r.anchor))
    }

    @Test("A zero size falls back to fallbackSize")
    func fallbackSize() {
        let r = placement.resolve(bannerSize: .zero, safeFrame: safe, obstacles: [])

        #expect(r.frame.size == placement.fallbackSize)
    }

    @Test("A banner wider than the safe area is clamped")
    func clampsWidth() {
        let narrow = CGRect(x: 0, y: 0, width: 100, height: 300)
        let r = placement.resolve(bannerSize: CGSize(width: 500, height: 44), safeFrame: narrow, obstacles: [])

        #expect(r.frame.width <= narrow.width - 2 * placement.margin)
        #expect(narrow.contains(r.frame))
    }

    @Test("Landscape: a short tab bar still fits within the slide cap")
    func landscapeTabBar() {
        let land = CGRect(x: 59, y: 0, width: 844 - 118, height: 390 - 21)
        let tabBar = CGRect(x: 0, y: 390 - 21 - 32, width: 844, height: 32 + 21)
        let r = placement.resolve(bannerSize: pill, safeFrame: land, obstacles: [tabBar])

        #expect(r.anchor == .bottomCenter)
        #expect(r.isFree)
        #expect(!r.frame.intersects(tabBar))
    }
}
