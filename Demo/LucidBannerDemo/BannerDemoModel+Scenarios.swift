//
//  BannerDemoModel+Scenarios.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  Catalog scenarios: each method shows one LucidBanner feature.
//  They are listed, grouped by topic, in `CatalogSections`.
//

import SwiftUI
import LucidBanner

extension BannerDemoModel {

    // MARK: - Basics

    func showPosition(_ position: LucidBanner.VerticalPosition) {
        let name = DemoOptions.positions.first { $0.position == position }?.name ?? "?"
        show(
            LucidBannerPayload(
                title: "Hello from the \(name.lowercased())",
                subtitle: "Swipe to dismiss, or wait 3 seconds",
                systemImage: "hand.wave.fill",
                imageAnimation: .wiggle,
                imageColor: .orange,
                vPosition: position,
                verticalMargin: position == .center ? 0 : 8,
                horizontalLayout: .stretch(margins: 12),
                autoDismissAfter: 3,
                swipeToDismiss: true
            ),
            name: "Position \(name)"
        )
    }

    @discardableResult
    func showStage(_ option: StageOption) -> Int? {
        let content: (title: String, subtitle: String, symbol: String) = switch option {
        case .success: ("Upload complete", "3 files are now available offline", "checkmark.circle.fill")
        case .error: ("Upload failed", "The server could not be reached", "xmark.octagon.fill")
        case .warning: ("Low storage", "Less than 1 GB left on the server", "exclamationmark.triangle.fill")
        case .info, .none: ("Did you know?", "Banners can carry a semantic stage", "info.circle.fill")
        }

        return show(
            LucidBannerPayload(
                title: content.title,
                subtitle: content.subtitle,
                systemImage: content.symbol,
                imageAnimation: option == .success ? .bounce : .none,
                stage: option.stage,
                imageColor: option.color,
                vPosition: .top,
                verticalMargin: 8,
                horizontalLayout: .stretch(margins: 12),
                autoDismissAfter: 3,
                swipeToDismiss: true
            ),
            name: "Stage \(option.title)"
        )
    }

    func cycleIconAnimations() {
        let animations = DemoOptions.animations.filter { $0.style != .none }
        guard let first = animations.first,
              let token = show(
                LucidBannerPayload(
                    title: "Icon animations",
                    subtitle: first.name,
                    systemImage: "bell.fill",
                    imageAnimation: first.style,
                    imageColor: .accentColor,
                    vPosition: .top,
                    verticalMargin: 8,
                    horizontalLayout: .stretch(margins: 12),
                    swipeToDismiss: true
                ),
                name: "Icon animations"
              )
        else { return }

        Task { [weak self] in
            for item in animations.dropFirst() {
                try? await Task.sleep(for: .seconds(1.6))
                guard let self, self.isAlive(token) else { return }
                self.update(.init(subtitle: item.name, imageAnimation: item.style), token: token)
            }
            try? await Task.sleep(for: .seconds(1.6))
            self?.dismiss(token: token, reason: "Icon animations finished")
        }
    }

    // MARK: - Policies & queue

    /// Three requests with `.enqueue`: they are shown one after the other.
    func showQueue() {
        for index in 1...3 {
            show(
                LucidBannerPayload(
                    title: "Queued banner \(index) of 3",
                    subtitle: "Policy .enqueue — shown in FIFO order",
                    systemImage: "\(index).circle.fill",
                    imageColor: .accentColor,
                    vPosition: .top,
                    verticalMargin: 8,
                    horizontalLayout: .stretch(margins: 12),
                    autoDismissAfter: 1.5
                ),
                policy: .enqueue,
                name: "Enqueue #\(index)"
            )
        }
    }

    /// A banner replaced by a new request with `.replace`.
    func showReplace() {
        show(
            LucidBannerPayload(
                title: "This banner will be replaced",
                subtitle: "Wait a second…",
                systemImage: "hourglass",
                imageAnimation: .rotate,
                vPosition: .top,
                verticalMargin: 8,
                horizontalLayout: .stretch(margins: 12)
            ),
            name: "Original"
        )

        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.2))
            self?.show(
                LucidBannerPayload(
                    title: "Replacement",
                    subtitle: "Policy .replace dismissed the previous banner",
                    systemImage: "arrow.2.squarepath",
                    stage: .success,
                    imageColor: .green,
                    vPosition: .top,
                    verticalMargin: 8,
                    horizontalLayout: .stretch(margins: 12),
                    autoDismissAfter: 2
                ),
                policy: .replace,
                name: "Replacement"
            )
        }
    }

    /// A request ignored with `.drop` while another banner is visible.
    func showDrop() {
        let active = show(
            LucidBannerPayload(
                title: "Active banner",
                subtitle: "A .drop request was just ignored — see the log",
                systemImage: "hand.raised.fill",
                imageColor: .orange,
                vPosition: .top,
                verticalMargin: 8,
                horizontalLayout: .stretch(margins: 12),
                autoDismissAfter: 2.5
            ),
            name: "Active"
        )
        let dropped = show(
            LucidBannerPayload(title: "You should never see this", vPosition: .top),
            policy: .drop,
            name: "Dropped"
        )
        record("Dropped token alive: \(isAlive(dropped)); active token \(active.map(String.init) ?? "nil") alive: \(isAlive(active))")
    }

    // MARK: - Layout

    func showLayout(_ option: LayoutOption) {
        show(
            LucidBannerPayload(
                title: "Horizontal layout: \(option.title)",
                subtitle: option.usesWidth ? "Fixed width of 300 pt" : "Full width with 12 pt margins",
                systemImage: "rectangle.split.3x1",
                imageColor: .accentColor,
                vPosition: .bottom,
                verticalMargin: 8,
                horizontalLayout: option.layout(width: 300, margin: 12),
                autoDismissAfter: 2.5,
                swipeToDismiss: true
            ),
            name: "Layout \(option.title)"
        )
    }

    func showPresentationStyle(_ style: LucidBanner.PresentationStyle) {
        let name = DemoOptions.presentationStyles.first { $0.style == style }?.name ?? "?"
        show(
            LucidBannerPayload(
                title: "Presentation: \(name)",
                subtitle: "Watch how it appears and disappears",
                systemImage: "wand.and.stars",
                imageColor: .purple,
                presentationStyle: style,
                vPosition: .center,
                horizontalLayout: .centered(width: 300),
                autoDismissAfter: 1.5
            ),
            name: "Presentation \(name)"
        )
    }

    func showIgnoringSafeArea() {
        show(
            LucidBannerPayload(
                title: "respectsSafeArea: false",
                subtitle: "Constrained to the window edges, under the home indicator",
                systemImage: "rectangle.bottomthird.inset.filled",
                imageColor: .accentColor,
                vPosition: .bottom,
                horizontalLayout: .stretch(margins: 0),
                respectsSafeArea: false,
                autoDismissAfter: 3,
                swipeToDismiss: true
            ),
            name: "Ignore safe area"
        )
    }

    // MARK: - Interaction

    func showSwipeToDismiss() {
        show(
            LucidBannerPayload(
                title: "Swipe me up",
                subtitle: "swipeToDismiss: true, no auto-dismiss",
                systemImage: "hand.draw.fill",
                imageColor: .accentColor,
                vPosition: .top,
                verticalMargin: 8,
                horizontalLayout: .stretch(margins: 12),
                swipeToDismiss: true
            ),
            name: "Swipe to dismiss"
        )
    }

    func showDraggable() {
        show(
            LucidBannerPayload(
                title: "Drag me around",
                subtitle: "draggable: true",
                systemImage: "arrow.up.and.down.and.arrow.left.and.right",
                imageColor: .accentColor,
                vPosition: .center,
                horizontalLayout: .centered(width: 300),
                draggable: true
            ),
            name: "Draggable",
            buttonTitle: "Close",
            onButtonTap: { [weak self] token in
                self?.dismiss(token: token, reason: "Close button")
            }
        )
    }

    func showBlocking() {
        show(
            LucidBannerPayload(
                title: "Blocking banner",
                subtitle: "The app below cannot be touched until you tap Done",
                systemImage: "lock.fill",
                imageColor: .orange,
                vPosition: .center,
                horizontalLayout: .centered(width: 320),
                blocksTouches: true
            ),
            name: "Blocking",
            buttonTitle: "Done",
            onButtonTap: { [weak self] token in
                self?.dismiss(token: token, reason: "Done button")
            }
        )
    }

    func showTappable() {
        show(
            LucidBannerPayload(
                title: "Tap me",
                subtitle: "The onTap callback writes to the event log",
                systemImage: "hand.tap.fill",
                stage: .info,
                imageColor: .blue,
                vPosition: .top,
                verticalMargin: 8,
                horizontalLayout: .stretch(margins: 12),
                autoDismissAfter: 4,
                swipeToDismiss: true
            ),
            name: "Tap callback"
        )
    }

    // MARK: - Progress & variants

    /// Simulated upload: progress updates, Cancel button, success stage.
    ///
    /// - Parameters:
    ///   - minimizable: When `true`, tapping the banner minimizes it
    ///     to a compact pill (alternate variant) and tapping again restores it.
    ///   - steps: Number of progress updates, 150 ms apart. Defaults to
    ///     about 6 s (12 s when minimizable); the tour uses fewer.
    ///   - draggable: When `true`, the banner can be dragged out of the way
    ///     while the upload keeps running.
    ///   - horizontalLayout: The banner's horizontal layout.
    ///   - cancellable: When `false`, the banner has no Cancel button, so it
    ///     fits a narrow layout.
    func simulateUpload(
        minimizable: Bool,
        steps: Int? = nil,
        draggable: Bool = false,
        horizontalLayout: LucidBanner.HorizontalLayout = .stretch(margins: 12),
        cancellable: Bool = true
    ) {
        guard let token = show(
            LucidBannerPayload(
                title: "Uploading…",
                subtitle: "report.pdf — 0%",
                footnote: minimizable ? "Tap to minimize" : nil,
                systemImage: "arrow.up.circle.fill",
                imageAnimation: .pulse,
                progress: 0,
                stage: .info,
                imageColor: .blue,
                vPosition: .top,
                verticalMargin: 8,
                horizontalLayout: horizontalLayout,
                draggable: draggable
            ),
            name: minimizable ? "Minimizable upload" : "Upload",
            minimizable: minimizable,
            buttonTitle: cancellable ? "Cancel" : nil,
            onButtonTap: { [weak self] token in
                self?.dismiss(token: token, reason: "Cancel button")
            }
        ) else { return }

        Task { [weak self] in
            let steps = max(1, steps ?? (minimizable ? 80 : 40))
            for step in 1...steps {
                try? await Task.sleep(for: .milliseconds(150))
                guard let self, self.isAlive(token) else { return }
                let progress = Double(step) / Double(steps)
                self.update(.init(subtitle: "report.pdf — \(Int(progress * 100))%", progress: progress), token: token)
            }
            guard let self, self.isAlive(token) else { return }
            self.update(
                .init(
                    title: "Upload complete",
                    subtitle: "report.pdf",
                    footnote: "",
                    systemImage: "checkmark.circle.fill",
                    imageAnimation: .bounce,
                    progress: .nan,
                    stage: .success,
                    imageColor: .green,
                    autoDismissAfter: 2
                ),
                token: token
            )
        }
    }

    /// Indeterminate, blocking HUD that turns into a success message.
    func showHUD() {
        guard let token = show(
            LucidBannerPayload(
                title: "Saving…",
                subtitle: "Please wait",
                systemImage: "arrow.triangle.2.circlepath",
                imageAnimation: .rotate,
                imageColor: .accentColor,
                vPosition: .center,
                horizontalLayout: .centered(width: 260),
                blocksTouches: true
            ),
            name: "HUD"
        ) else { return }

        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            guard let self, self.isAlive(token) else { return }
            self.update(
                .init(
                    title: "Saved",
                    subtitle: "",
                    systemImage: "checkmark.circle.fill",
                    imageAnimation: .bounce,
                    stage: .success,
                    imageColor: .green,
                    autoDismissAfter: 1.2,
                    blocksTouches: false
                ),
                token: token
            )
        }
    }
}
