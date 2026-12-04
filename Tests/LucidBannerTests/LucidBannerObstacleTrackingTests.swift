//
//  LucidBannerObstacleTrackingTests.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//

import Testing
import CoreGraphics
@testable import LucidBanner

@Suite("Obstacle tracking")
struct LucidBannerObstacleTrackingTests {

    /// iPhone-like portrait window: 390 × 844, safe area 47 top / 34 bottom.
    let safe = CGRect(x: 0, y: 47, width: 390, height: 844 - 47 - 34)
    let pill = CGSize(width: 120, height: 44)

    /// Full iOS 26 floating tab bar and the same bar minimized on scroll.
    let fullTabBar = CGRect(x: 20, y: 762, width: 350, height: 62)
    let minimizedTabBar = CGRect(x: 20, y: 776, width: 62, height: 48)

    @Test("Identical obstacles are unchanged")
    func identicalObstacles() {
        #expect(!LucidBannerVariantCoordinator.obstaclesChanged(from: [fullTabBar], to: [fullTabBar]))
    }

    @Test("Sub-pixel differences are ignored")
    func subPixelNoise() {
        let nudged = fullTabBar.offsetBy(dx: 0.2, dy: -0.3)
        #expect(!LucidBannerVariantCoordinator.obstaclesChanged(from: [fullTabBar], to: [nudged]))
    }

    @Test("A resized bar is a change")
    func resizedBar() {
        #expect(LucidBannerVariantCoordinator.obstaclesChanged(from: [fullTabBar], to: [minimizedTabBar]))
    }

    @Test("An obstacle appearing or disappearing is a change")
    func countChange() {
        #expect(LucidBannerVariantCoordinator.obstaclesChanged(from: [], to: [fullTabBar]))
        #expect(LucidBannerVariantCoordinator.obstaclesChanged(from: [fullTabBar], to: []))
    }

    @Test("When the tab bar minimizes the pill follows it down, keeping its anchor")
    func pillFollowsMinimizingBar() {
        let placement = LucidBannerPlacement.automatic
        let above = placement.resolve(bannerSize: pill, safeFrame: safe, obstacles: [fullTabBar])
        let after = placement.resolve(bannerSize: pill, safeFrame: safe,
                                      obstacles: [minimizedTabBar], previous: above.anchor)

        #expect(above.isFree)
        #expect(after.isFree)
        #expect(after.anchor == above.anchor)
        #expect(after.frame.minY > above.frame.minY)
    }

    @Test("When the tab bar expands again the pill moves up and stays clear of it")
    func pillClearsExpandingBar() {
        let placement = LucidBannerPlacement.automatic
        let low = placement.resolve(bannerSize: pill, safeFrame: safe, obstacles: [minimizedTabBar])
        let after = placement.resolve(bannerSize: pill, safeFrame: safe,
                                      obstacles: [fullTabBar], previous: low.anchor)

        #expect(after.isFree)
        #expect(!after.frame.intersects(fullTabBar.insetBy(dx: -placement.spacing, dy: -placement.spacing)))
        #expect(after.frame.minY < low.frame.minY)
    }
}
