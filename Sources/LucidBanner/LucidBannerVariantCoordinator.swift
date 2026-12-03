//
//  LucidBannerVariantCoordinator.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  Coordinates semantic variant transitions for a single
//  scene-scoped LucidBanner instance.
//
//  LucidBannerVariantCoordinator is UI-agnostic and does not
//  perform layout decisions directly. Instead, it delegates
//  alternate-variant resolution to an external resolver,
//  keeping presentation mechanics separate from semantic intent.
//
//  Responsibilities:
//  - Toggle between standard and alternate variants.
//  - Snapshot and restore payload overrides safely.
//  - Recompute alternate positioning when layout changes.
//  - Maintain token safety against stale banners.
//
//  Invariants:
//  - Bound to exactly one LucidBanner instance.
//  - Never drives a banner that is no longer alive.
//  - Never mutates payload directly without going through LucidBanner.
//  - Never assumes global singleton state.
//

@preconcurrency import UIKit

/// UI-agnostic coordinator responsible for toggling a single active
/// `LucidBanner` between standard and alternate variants.
///
/// This coordinator is *scene-scoped* by design:
/// it is bound to a single `LucidBanner` instance (which is itself bound to one UIWindowScene).
///
/// The coordinator does not decide layout or behavior.
/// All variant-specific decisions are resolved externally via a resolver.
@MainActor
public final class LucidBannerVariantCoordinator {

    /// Context passed to the external resolver.
    /// All coordinates are expressed in window space.
    public struct ResolveContext {
        public let token: Int
        public let state: LucidBannerState
        public let hostView: UIView
        public let window: UIWindow
        public let bounds: CGRect
        public let safeAreaInsets: UIEdgeInsets
    }

    /// Resolution for the alternate variant.
    ///
    /// - `targetPoint` is optional and expressed in window coordinates.
    /// - `placement` is optional: when set (and `targetPoint` is `nil`), the
    ///   coordinator measures the banner after the payload update and picks
    ///   a free spot automatically, avoiding `LucidBannerObstacles`.
    /// - `payloadUpdate` is optional and applied when entering the alternate variant.
    public struct VariantResolution {
        public let targetPoint: CGPoint?
        public let placement: LucidBannerPlacement?
        public let payloadUpdate: LucidBannerPayload.Update?

        public init(
            targetPoint: CGPoint? = nil,
            placement: LucidBannerPlacement? = nil,
            payloadUpdate: LucidBannerPayload.Update? = nil
        ) {
            self.targetPoint = targetPoint
            self.placement = placement
            self.payloadUpdate = payloadUpdate
        }
    }

    /// External resolver defining alternate-variant behavior.
    public typealias ResolveVariantHandler =
        @MainActor (_ context: ResolveContext) -> VariantResolution

    // MARK: - Stored Properties

    private unowned let banner: LucidBanner

    private var currentToken: Int?
    private var resolveHandler: ResolveVariantHandler?
    private var orientationObserver: NSObjectProtocol?
    private var standardPayloadSnapshot: LucidBannerPayload?

    /// Anchor chosen by the last automatic placement (hysteresis).
    private var lastPlacementAnchor: LucidBannerPlacement.Anchor?

    /// Anchor chosen by the last automatic placement, if any.
    public var currentPlacementAnchor: LucidBannerPlacement.Anchor? {
        lastPlacementAnchor
    }

    // MARK: - Initialization

    /// Creates a coordinator bound to a single `LucidBanner` instance.
    ///
    /// - Important:
    ///   In multi-window environments, create one coordinator per scene/banner instance.
    ///   Do not share this coordinator across scenes.
    ///
    /// - Parameter banner: The scene-scoped `LucidBanner` instance this coordinator controls.
    public init(banner: LucidBanner) {
        self.banner = banner

        // Fallback: if you don't have a more precise layout-change signal,
        // listen to device orientation changes and refresh the alternate position.
        orientationObserver = NotificationCenter.default.addObserver(
            forName: UIDevice.orientationDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(100))
                self.refreshPosition(animated: true)
            }
        }
    }

    deinit {
        if let orientationObserver {
            NotificationCenter.default.removeObserver(orientationObserver)
        }
    }

    // MARK: - Registration

    /// Registers the active banner token and the external variant resolver.
    ///
    /// If `token` is `nil`, the coordinator state is cleared.
    public func register(token: Int?, resolveVariant: @escaping ResolveVariantHandler) {
        guard let token else {
            clear()
            return
        }

        currentToken = token
        resolveHandler = resolveVariant
    }

    // MARK: - Public API

    /// Handles a tap coming from the SwiftUI banner content.
    public func handleTap(_ state: LucidBannerState) {
        guard let token = currentToken else { return }

        guard banner.isAlive(token) else {
            clear()
            return
        }

        switch state.variant {
        case .standard:
            applyAlternateVariant(state)

        case .alternate:
            applyStandardVariant(state)
        }
    }

    /// Call this when the banner’s window/layout changes (preferred over orientation notifications).
    public func notifyLayoutChanged(animated: Bool) {
        refreshPosition(animated: animated)
    }

    // MARK: - Internal Helpers

    private func clear() {
        currentToken = nil
        resolveHandler = nil
        standardPayloadSnapshot = nil
        lastPlacementAnchor = nil
    }

    private func refreshPosition(animated: Bool) {
        guard let token = currentToken else { return }

        guard banner.isAlive(token) else {
            clear()
            return
        }

        guard let state = banner.currentState(for: token) else { return }

        if state.variant == .alternate {
            guard
                let resolution = resolvedVariant(for: token, state: state),
                let point = targetPoint(for: resolution, token: token)
            else { return }

            banner.move(
                toX: point.x,
                y: point.y,
                for: token,
                animated: animated
            )
        } else {
            banner.resetPosition(for: token, animated: animated)
        }
    }

    private func applyAlternateVariant(_ state: LucidBannerState) {
        guard let token = currentToken,
              let resolution = resolvedVariant(for: token, state: state)
        else {
            return
        }

        state.variant = .alternate

        // Snapshot standard payload once.
        if standardPayloadSnapshot == nil {
            standardPayloadSnapshot = state.payload
        }

        // Apply externally resolved payload update.
        if let update = resolution.payloadUpdate {
            banner.update(payload: update, for: token)
        }

        // Disable dragging while in alternate variant.
        banner.setDraggingEnabled(false, for: token)
        banner.requestRelayout(animated: false)
        banner.currentHostView(for: token)?.transform = .identity

        // Apply explicit or automatic movement only if requested.
        if let point = targetPoint(for: resolution, token: token) {
            banner.move(
                toX: point.x,
                y: point.y,
                for: token,
                animated: true
            )
        }
    }

    private func applyStandardVariant(_ state: LucidBannerState) {
        guard let token = currentToken else { return }

        state.variant = .standard
        lastPlacementAnchor = nil

        // Restore original payload if it was overridden.
        if let snapshot = standardPayloadSnapshot {
            banner.update(
                payload: .init(from: snapshot),
                for: token
            )
            standardPayloadSnapshot = nil
        }

        if state.payload.draggable {
            banner.setDraggingEnabled(true, for: token)
        }

        banner.requestRelayout(animated: false)
        banner.resetPosition(for: token, animated: true)
    }

    /// Returns the explicit target point, or computes one from `placement`
    /// using the banner's measured size and the current obstacles.
    private func targetPoint(for resolution: VariantResolution, token: Int) -> CGPoint? {
        if let point = resolution.targetPoint {
            return point
        }
        guard let placement = resolution.placement,
              let hostView = banner.currentHostView(for: token),
              let window = hostView.window
        else {
            return nil
        }

        // Make sure the size reflects the payload update just applied.
        window.layoutIfNeeded()

        let safeFrame = window.bounds.inset(by: window.safeAreaInsets)
        let obstacles = LucidBannerObstacles.frames(in: banner.windowScene, convertedTo: window)

        let result = placement.resolve(
            bannerSize: hostView.bounds.size,
            safeFrame: safeFrame,
            obstacles: obstacles,
            previous: lastPlacementAnchor
        )
        lastPlacementAnchor = result.anchor
        return result.center
    }

    private func resolvedVariant(for token: Int, state: LucidBannerState) -> VariantResolution? {
        guard let resolveHandler else { return nil }

        guard let hostView = banner.currentHostView(for: token),
              let window = hostView.window else {
            return nil
        }

        let context = ResolveContext(
            token: token,
            state: state,
            hostView: hostView,
            window: window,
            bounds: window.bounds,
            safeAreaInsets: window.safeAreaInsets
        )

        return resolveHandler(context)
    }
}
