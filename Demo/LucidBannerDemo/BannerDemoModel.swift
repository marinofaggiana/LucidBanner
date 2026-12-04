//
//  BannerDemoModel.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  Per-window model of the demo. It owns the scene-scoped LucidBanner
//  (obtained from `LucidBannerRegistry`), a variant coordinator for
//  minimizable banners, and an event log that makes tokens, callbacks
//  and check results visible on screen.
//
//  Scenarios live in extensions (`BannerDemoModel+Scenarios`,
//  `BannerDemoModel+Checks`); this file holds the shared plumbing.
//

import SwiftUI
import UIKit
import LucidBanner

final class BannerDemoModel: ObservableObject {

    /// Most recent events first.
    @Published private(set) var log: [DemoLogEntry] = []

    /// Token of the last banner requested from this window.
    @Published private(set) var lastToken: Int?

    /// Banner instance of this window's scene.
    private(set) var banner: LucidBanner?

    /// Coordinator toggling the minimized variant of the active banner.
    private(set) var coordinator: LucidBannerVariantCoordinator?

    /// When `true`, the minimized pill may only use the bottom-trailing
    /// corner and cannot slide, which forces the compact payload next to
    /// an obstacle. Used by the Automatic placement screen.
    @Published var forceCompactPlacement = false

    /// Opens the Automatic placement screen (also used by `-demoScenario placement`).
    @Published var showsPlacementDemo = false

    /// Opens the Minimizing tab bar screen (also used by `-demoScenario tabbar`).
    @Published var showsTabBarDemo = false

    /// Scene this model is attached to.
    var windowScene: UIWindowScene? {
        banner?.windowScene
    }

    // MARK: - Scene

    /// Binds the model to the scene of its window.
    func attach(to scene: UIWindowScene) {
        guard banner?.windowScene !== scene else { return }
        let isFirstAttach = banner == nil
        let banner = LucidBannerRegistry.shared.banner(for: scene)
        self.banner = banner
        coordinator = LucidBannerVariantCoordinator(banner: banner)
        record("Attached to window scene \(scene.session.persistentIdentifier.prefix(8))")

        if isFirstAttach {
            runLaunchScenario()
        }
    }

    // MARK: - Presentation

    /// Presents a banner rendered by `DemoBannerView` and logs its token.
    ///
    /// - Parameters:
    ///   - payload: Banner configuration.
    ///   - policy: Show policy used when another banner is active.
    ///   - name: Label used in the event log.
    ///   - minimizable: Tapping the banner toggles a compact variant at the bottom.
    ///   - buttonTitle: Optional trailing button.
    ///   - onButtonTap: Called with the banner's own token when the button is tapped.
    /// - Returns: The token returned by `show`, or `nil` if no scene is attached yet.
    @discardableResult
    func show(
        _ payload: LucidBannerPayload,
        policy: LucidBanner.ShowPolicy = .enqueue,
        name: String,
        minimizable: Bool = false,
        buttonTitle: String? = nil,
        onButtonTap: ((Int) -> Void)? = nil
    ) -> Int? {
        guard let banner else {
            record("\(name): no window scene yet")
            return nil
        }

        let coordinator = minimizable ? self.coordinator : nil

        // The button handler needs the banner's own token, which is only known
        // once `show` returns. The closure captures the variable, and it is
        // read at tap time, after the assignment below.
        var token = 0
        let buttonAction: (() -> Void)? = onButtonTap.map { action in
            { action(token) }
        }
        token = banner.show(
            payload: payload,
            policy: policy,
            onTap: { [weak self] tappedToken, stage in
                let tokenText = tappedToken.map(String.init) ?? "nil"
                self?.record("onTap: token \(tokenText), stage \(stage?.rawValue ?? "nil")")
            },
            content: { state in
                DemoBannerView(
                    state: state,
                    coordinator: coordinator,
                    buttonTitle: buttonTitle,
                    onButtonTap: buttonAction
                )
            }
        )

        if let coordinator {
            coordinator.register(token: token) { [weak self] _ in
                // Minimized: a compact pill placed automatically, away from
                // tab bars, toolbars and views marked as obstacles.
                let forceCompact = self?.forceCompactPlacement ?? false
                return LucidBannerVariantCoordinator.VariantResolution(
                    placement: forceCompact
                        ? LucidBannerPlacement(anchors: [.bottomTrailing], maxShiftFraction: 0)
                        : .automatic,
                    payloadUpdate: LucidBannerPayload.Update(horizontalLayout: .centered(width: 120)),
                    compactPayloadUpdate: LucidBannerPayload.Update(horizontalLayout: .centered(width: 56))
                )
            }
        }

        lastToken = token
        let status = banner.isAlive(token) ? "visible" : "not alive (queued or dropped)"
        record("\(name): show(policy: .\(policy)) → token \(token), \(status)")
        return token
    }

    /// Minimizes the last banner after `delay`, as if it had been tapped.
    func minimizeActive(after delay: Duration) {
        Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard let self,
                  let token = self.lastToken,
                  let state = self.banner?.currentState(for: token),
                  state.variant == .standard
            else { return }
            self.coordinator?.handleTap(state)
        }
    }

    /// Applies a partial update to a banner.
    func update(_ update: LucidBannerPayload.Update, token: Int?) {
        banner?.update(payload: update, for: token)
    }

    /// Whether `token` identifies the visible banner.
    func isAlive(_ token: Int?) -> Bool {
        banner?.isAlive(token) ?? false
    }

    // MARK: - Dismissal

    /// Dismisses the banner identified by `token` (active or queued).
    func dismiss(token: Int?, reason: String) {
        guard let banner else { return }
        let tokenText = token.map(String.init) ?? "nil"
        record("\(reason): dismiss(for: \(tokenText))")
        banner.dismiss(for: token)
    }

    /// Dismisses whatever banner is active, whoever presented it.
    func dismissActive() {
        record("dismiss() without token")
        banner?.dismiss()
    }

    /// Dismisses the active banner and clears the queue.
    func dismissAll() {
        record("dismissAll()")
        banner?.dismissAll()
    }

    // MARK: - Log

    func record(_ text: String) {
        log.insert(DemoLogEntry(text: text), at: 0)
        if log.count > 100 {
            log.removeLast(log.count - 100)
        }
    }

    func clearLog() {
        log.removeAll()
    }
}
