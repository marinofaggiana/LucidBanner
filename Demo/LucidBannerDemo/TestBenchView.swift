//
//  TestBenchView.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  Manual checks for behaviors that need a real window scene:
//  key window and keyboard, token-scoped dismissal, multiple windows
//  on iPad, and VoiceOver. Results are written to the event log below.
//

import SwiftUI

struct TestBenchView: View {
    @EnvironmentObject private var model: BannerDemoModel
    @Environment(\.supportsMultipleWindows) private var supportsMultipleWindows
    @Environment(\.openWindow) private var openWindow

    @State private var text = ""
    @State private var bannerOnKeystroke = true

    var body: some View {
        Form {
            keyWindowSection
            tokenSection
            windowsSection
            voiceOverSection
            EventLogSection(limit: 8)
        }
        .navigationTitle("Test bench")
    }

    // MARK: - Sections

    private var keyWindowSection: some View {
        Section {
            ScenarioRow(title: "Check the key window", detail: "Logs which window is key while a banner is visible", symbol: "key.fill") {
                model.checkKeyWindow()
            }
            Toggle("Show a banner on every keystroke", isOn: $bannerOnKeystroke)
            TextField("Type here", text: $text)
                .onChange(of: text) { _, newValue in
                    guard bannerOnKeystroke, !newValue.isEmpty else { return }
                    model.showTypingBanner(text: newValue)
                }
        } header: {
            Text("Key window and keyboard")
        } footer: {
            Text("Expected: the log reports PASS, and the keyboard stays up and keeps receiving input while banners appear.")
        }
    }

    private var tokenSection: some View {
        Section {
            ScenarioRow(title: "Dismiss a queued banner by token", detail: "A stays visible, B must never appear", symbol: "list.bullet.rectangle") {
                model.checkQueuedDismiss()
            }
            ScenarioRow(title: "Dismiss with a stale token", detail: "A stale token must not close banner B", symbol: "clock.arrow.circlepath") {
                model.checkStaleToken()
            }
            ScenarioRow(title: "dismiss() without a token", detail: "Closes the active banner, whoever presented it", symbol: "xmark.circle") {
                model.dismissActive()
            }
        } header: {
            Text("Token-scoped dismissal")
        } footer: {
            Text("Expected: both checks log PASS.")
        }
    }

    private var windowsSection: some View {
        Section {
            if supportsMultipleWindows {
                Button("Open another window", systemImage: "plus.rectangle.on.rectangle") {
                    openWindow(id: "main")
                }
            }
            ScenarioRow(title: "Show a banner in 3 seconds", detail: "Then focus another window or app", symbol: "timer") {
                model.showDelayed(seconds: 3)
            }
        } header: {
            Text("Multiple windows")
        } footer: {
            Text(supportsMultipleWindows
                 ? "On iPad, put two windows side by side (Split View or Stage Manager). Expected: the banner appears in this window even when it is not focused, and moving the other window to the background does not dismiss it."
                 : "Multiple windows are available on iPad.")
        }
    }

    private var voiceOverSection: some View {
        Section {
            ScenarioRow(title: "Announced banner", detail: "Texts are read, focus does not move", symbol: "speaker.wave.2.fill") {
                model.showAnnouncedBanner()
            }
            ScenarioRow(title: "Blocking banner", detail: "VoiceOver focus moves into the banner", symbol: "lock.fill") {
                model.showBlocking()
            }
            ScenarioRow(title: "Stage change", detail: "Progress is silent, the final error is announced", symbol: "exclamationmark.bubble.fill") {
                model.showStageChangeAnnouncement()
            }
        } header: {
            Text("VoiceOver")
        } footer: {
            Text("Turn on VoiceOver first. Expected: banner texts and buttons can be reached by swiping, and are not read as a single \"Banner\" element.")
        }
    }
}
