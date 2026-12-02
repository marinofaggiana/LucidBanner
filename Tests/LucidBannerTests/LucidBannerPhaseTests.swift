//
//  LucidBannerPhaseTests.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//

import Testing
@testable import LucidBanner

@Suite("LucidBannerPhase")
struct LucidBannerPhaseTests {

    @Test("Only idle is not busy")
    func isBusy() {
        #expect(!LucidBannerPhase.idle.isBusy)
        #expect(LucidBannerPhase.presenting.isBusy)
        #expect(LucidBannerPhase.visible.isBusy)
        #expect(LucidBannerPhase.dismissing.isBusy)
    }

    @Test("Only presenting and dismissing are transitioning")
    func isTransitioning() {
        #expect(!LucidBannerPhase.idle.isTransitioning)
        #expect(LucidBannerPhase.presenting.isTransitioning)
        #expect(!LucidBannerPhase.visible.isTransitioning)
        #expect(LucidBannerPhase.dismissing.isTransitioning)
    }
}
