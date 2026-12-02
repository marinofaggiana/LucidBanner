//
//  LucidBannerStageTests.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//

import Testing
@testable import LucidBanner

@Suite("LucidBanner.Stage")
struct LucidBannerStageTests {

    @Test("Known stages round-trip through rawValue",
          arguments: [LucidBanner.Stage.success, .error, .info, .warning, .button, .placeholder])
    func roundTrip(stage: LucidBanner.Stage) {
        #expect(LucidBanner.Stage(rawValue: stage.rawValue) == stage)
    }

    @Test("Known raw values are matched case-insensitively")
    func caseInsensitive() {
        #expect(LucidBanner.Stage(rawValue: "SUCCESS") == .success)
        #expect(LucidBanner.Stage(rawValue: "Error") == .error)
    }

    @Test("Unknown raw values become custom, preserving the original string")
    func custom() {
        let stage = LucidBanner.Stage(rawValue: "Uploading")

        #expect(stage == .custom("Uploading"))
        #expect(stage.rawValue == "Uploading")
    }
}
