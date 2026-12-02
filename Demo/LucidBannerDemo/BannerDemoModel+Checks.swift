//
//  BannerDemoModel+Checks.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  Manual checks for behaviors that are hard to cover with unit tests
//  because they need a real window scene. Each check writes its
//  expected and actual result to the event log.
//

import SwiftUI
import UIKit
import LucidBanner

extension BannerDemoModel {

    // MARK: - Key window

    /// The banner window must never become the scene's key window.
    func checkKeyWindow() {
        guard let token = show(
            LucidBannerPayload(
                title: "Key window check",
                subtitle: "Reading the scene's keyWindow…",
                systemImage: "key.fill",
                imageColor: .accentColor,
                vPosition: .top,
                verticalMargin: 8,
                horizontalLayout: .stretch(margins: 12)
            ),
            name: "Key window check"
        ) else { return }

        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(700))
            guard let self else { return }
            let keyWindow = self.windowScene?.keyWindow
            let typeName = keyWindow.map { String(describing: type(of: $0)) } ?? "nil"
            let passed = typeName != "LucidBannerWindow"
            self.record("keyWindow while a banner is visible: \(typeName) — \(passed ? "PASS" : "FAIL, the banner stole the key window")")
            self.dismiss(token: token, reason: "Key window check done")
        }
    }

    /// Shows a short banner; used while typing to verify the keyboard stays up.
    func showTypingBanner(text: String) {
        show(
            LucidBannerPayload(
                title: "You typed \(text.count) characters",
                subtitle: "The keyboard should stay up",
                systemImage: "keyboard",
                imageColor: .accentColor,
                vPosition: .top,
                verticalMargin: 8,
                horizontalLayout: .stretch(margins: 12),
                autoDismissAfter: 1
            ),
            policy: .replace,
            name: "Typing"
        )
    }

    // MARK: - Token-scoped dismissal

    /// `dismiss(for:)` with a queued token removes only that request.
    func checkQueuedDismiss() {
        // Start from a clean state, so A is presented immediately.
        banner?.dismissAll(animated: false)

        let first = show(
            LucidBannerPayload(
                title: "A — stays visible",
                subtitle: "B was queued and then removed by its token",
                systemImage: "a.circle.fill",
                imageColor: .accentColor,
                vPosition: .top,
                verticalMargin: 8,
                horizontalLayout: .stretch(margins: 12),
                autoDismissAfter: 3
            ),
            name: "Banner A"
        )
        let second = show(
            LucidBannerPayload(
                title: "B — FAIL if you see this",
                systemImage: "b.circle.fill",
                stage: .error,
                imageColor: .red,
                vPosition: .top
            ),
            name: "Banner B"
        )
        dismiss(token: second, reason: "Remove queued B")

        let passed = isAlive(first) && !isAlive(second)
        record("Queued dismiss: A alive \(isAlive(first)), B alive \(isAlive(second)) — \(passed ? "PASS (B must never appear)" : "FAIL")")
    }

    /// `dismiss(for:)` with a stale token must not touch the visible banner.
    func checkStaleToken() {
        banner?.dismissAll(animated: false)

        guard let stale = show(
            LucidBannerPayload(
                title: "A — dismissed right away",
                systemImage: "a.circle.fill",
                vPosition: .top,
                verticalMargin: 8,
                horizontalLayout: .stretch(margins: 12)
            ),
            name: "Banner A"
        ) else { return }
        dismiss(token: stale, reason: "Dismiss A")

        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard let self,
                  let current = self.show(
                    LucidBannerPayload(
                        title: "B — must stay visible",
                        subtitle: "A stale token was used to dismiss",
                        systemImage: "b.circle.fill",
                        stage: .success,
                        imageColor: .green,
                        vPosition: .top,
                        verticalMargin: 8,
                        horizontalLayout: .stretch(margins: 12),
                        autoDismissAfter: 3
                    ),
                    name: "Banner B"
                  )
            else { return }

            try? await Task.sleep(for: .milliseconds(700))
            self.dismiss(token: stale, reason: "Dismiss with stale token A")
            try? await Task.sleep(for: .milliseconds(500))
            let passed = self.isAlive(current)
            self.record("Stale token: B alive \(passed) — \(passed ? "PASS" : "FAIL, a stale token closed another banner")")
        }
    }

    // MARK: - Multiple windows

    /// Shows a banner after a delay, so you can focus another window first.
    func showDelayed(seconds: Int) {
        record("A banner will appear in this window in \(seconds) s — focus another window meanwhile")
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            self?.show(
                LucidBannerPayload(
                    title: "Delayed banner",
                    subtitle: "Shown even if this window is not focused",
                    systemImage: "rectangle.split.2x1.fill",
                    imageColor: .accentColor,
                    vPosition: .top,
                    verticalMargin: 8,
                    horizontalLayout: .stretch(margins: 12),
                    autoDismissAfter: 3
                ),
                name: "Delayed"
            )
        }
    }

    // MARK: - VoiceOver

    /// Non-blocking banner: its texts are announced, focus does not move.
    func showAnnouncedBanner() {
        show(
            LucidBannerPayload(
                title: "New message",
                subtitle: "VoiceOver reads this without moving focus",
                systemImage: "envelope.fill",
                stage: .info,
                imageColor: .blue,
                vPosition: .top,
                verticalMargin: 8,
                horizontalLayout: .stretch(margins: 12),
                autoDismissAfter: 5,
                swipeToDismiss: true
            ),
            name: "VoiceOver announcement"
        )
    }

    /// Progress updates are not announced; the final stage change is.
    func showStageChangeAnnouncement() {
        guard let token = show(
            LucidBannerPayload(
                title: "Syncing…",
                subtitle: "0%",
                systemImage: "arrow.triangle.2.circlepath",
                imageAnimation: .rotate,
                progress: 0,
                stage: .info,
                imageColor: .blue,
                vPosition: .top,
                verticalMargin: 8,
                horizontalLayout: .stretch(margins: 12)
            ),
            name: "VoiceOver stage change"
        ) else { return }

        Task { [weak self] in
            for step in 1...10 {
                try? await Task.sleep(for: .milliseconds(300))
                guard let self, self.isAlive(token) else { return }
                self.update(.init(subtitle: "\(step * 10)%", progress: Double(step) / 10), token: token)
            }
            guard let self, self.isAlive(token) else { return }
            self.update(
                .init(
                    title: "Sync failed",
                    subtitle: "VoiceOver announces this stage change",
                    systemImage: "xmark.octagon.fill",
                    imageAnimation: LucidBanner.LucidBannerAnimationStyle.none,
                    progress: .nan,
                    stage: .error,
                    imageColor: .red,
                    autoDismissAfter: 4
                ),
                token: token
            )
        }
    }
}
