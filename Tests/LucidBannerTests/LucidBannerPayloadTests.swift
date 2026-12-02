//
//  LucidBannerPayloadTests.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//

import Testing
@testable import LucidBanner

@Suite("LucidBannerPayload")
struct LucidBannerPayloadTests {

    // MARK: - Initialization

    @Test("Empty or whitespace-only texts are normalized to nil")
    func textNormalization() {
        let payload = LucidBannerPayload(title: "  ", subtitle: "", footnote: " note ")

        #expect(payload.title == nil)
        #expect(payload.subtitle == nil)
        #expect(payload.footnote == "note")
    }

    @Test("Progress is clamped to 0...1", arguments: [(-1.0, 0.0), (0.5, 0.5), (2.0, 1.0)])
    func progressClamped(input: Double, expected: Double) {
        #expect(LucidBannerPayload(progress: input).progress == expected)
    }

    // MARK: - Merge

    @Test("An empty update changes nothing and needs no relayout")
    func emptyUpdate() {
        var payload = LucidBannerPayload(title: "Title", progress: 0.3)
        let result = LucidBannerPayload.Update().merge(into: &payload)

        #expect(payload.title == "Title")
        #expect(payload.progress == 0.3)
        #expect(!result.needsRelayout)
        #expect(!result.contentChanged)
        #expect(!result.stageChanged)
    }

    @Test("Changing the title updates content and needs relayout")
    func titleChange() {
        var payload = LucidBannerPayload(title: "Old")
        let result = LucidBannerPayload.Update(title: "New").merge(into: &payload)

        #expect(payload.title == "New")
        #expect(result.needsRelayout)
        #expect(result.contentChanged)
    }

    @Test("An empty string clears the title")
    func titleClear() {
        var payload = LucidBannerPayload(title: "Old")
        _ = LucidBannerPayload.Update(title: "").merge(into: &payload)

        #expect(payload.title == nil)
    }

    @Test("Setting the same title is not a change")
    func titleUnchanged() {
        var payload = LucidBannerPayload(title: "Same")
        let result = LucidBannerPayload.Update(title: "Same").merge(into: &payload)

        #expect(!result.needsRelayout)
        #expect(!result.contentChanged)
    }

    @Test("Updating an existing progress value does not need relayout")
    func progressUpdate() {
        var payload = LucidBannerPayload(progress: 0.2)
        let result = LucidBannerPayload.Update(progress: 0.8).merge(into: &payload)

        #expect(payload.progress == 0.8)
        #expect(result.contentChanged)
        #expect(!result.needsRelayout)
    }

    @Test("Showing progress for the first time needs relayout")
    func progressAppears() {
        var payload = LucidBannerPayload()
        let result = LucidBannerPayload.Update(progress: 0.1).merge(into: &payload)

        #expect(payload.progress == 0.1)
        #expect(result.needsRelayout)
    }

    @Test("Progress updates are clamped")
    func progressUpdateClamped() {
        var payload = LucidBannerPayload(progress: 0.5)
        _ = LucidBannerPayload.Update(progress: 5).merge(into: &payload)

        #expect(payload.progress == 1)
    }

    @Test("NaN progress clears the indicator and needs relayout")
    func progressClear() {
        var payload = LucidBannerPayload(progress: 0.5)
        let result = LucidBannerPayload.Update(progress: .nan).merge(into: &payload)

        #expect(payload.progress == nil)
        #expect(result.needsRelayout)
    }

    @Test("A stage change is reported")
    func stageChange() {
        var payload = LucidBannerPayload(stage: .info)
        let result = LucidBannerPayload.Update(stage: .success).merge(into: &payload)

        #expect(payload.stage == .success)
        #expect(result.stageChanged)
    }

    @Test("Restoring a snapshot clears values that were nil in the snapshot")
    func restoreSnapshot() {
        let snapshot = LucidBannerPayload(title: "Standard")
        var payload = snapshot
        _ = LucidBannerPayload.Update(
            subtitle: "Alternate",
            systemImage: "star",
            progress: 0.4,
            stage: .warning
        ).merge(into: &payload)

        _ = LucidBannerPayload.Update(from: snapshot).merge(into: &payload)

        #expect(payload.title == "Standard")
        #expect(payload.subtitle == nil)
        #expect(payload.systemImage == nil)
        #expect(payload.progress == nil)
        #expect(payload.stage == nil)
    }
}
