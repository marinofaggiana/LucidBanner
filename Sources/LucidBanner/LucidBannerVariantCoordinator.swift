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
//  - Recompute alternate positioning when layout changes, including
//    bars that move or resize on their own (for example, a tab bar that
//    minimizes on scroll).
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
    /// - `compactPayloadUpdate` is optional and only used with `placement`:
    ///   when no spot is free at the regular size, it is applied and
    ///   `LucidBannerState.isCompact` becomes `true`. When the regular size
    ///   fits again, `payloadUpdate` is reapplied, so the compact update
    ///   should only change fields that `payloadUpdate` also sets
    ///   (typically `horizontalLayout`).
    public struct VariantResolution {
        public let targetPoint: CGPoint?
        public let placement: LucidBannerPlacement?
        public let payloadUpdate: LucidBannerPayload.Update?
        public let compactPayloadUpdate: LucidBannerPayload.Update?

        public init(
            targetPoint: CGPoint? = nil,
            placement: LucidBannerPlacement? = nil,
            payloadUpdate: LucidBannerPayload.Update? = nil,
            compactPayloadUpdate: LucidBannerPayload.Update? = nil
        ) {
            self.targetPoint = targetPoint
            self.placement = placement
            self.payloadUpdate = payloadUpdate
            self.compactPayloadUpdate = compactPayloadUpdate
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

    /// Whether the alternate variant is positioned by `placement`.
    private var usesAutomaticPlacement = false

    /// Regular alternate size, remembered while in compact mode.
    private var compactRegularSize: CGSize?

    /// Guards against re-entrant size notifications while the
    /// coordinator itself is changing payload or layout.
    private var isAdjustingLayout = false

    /// Obstacle frames used by the last automatic placement.
    private var lastObstacleFrames: [CGRect] = []

    /// Polls the obstacles while an automatically placed alternate variant
    /// is visible, so bars that move or resize on their own are followed.
    private var obstacleTimer: Timer?

    /// How often obstacles are checked while the alternate variant is visible.
    private static let obstacleCheckInterval: TimeInterval = 0.1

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
        banner.hostSizeObserver = self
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

    /// Called by `LucidBanner` when the host view size changes.
    /// Re-places an automatically placed alternate variant, so a pill
    /// that grows (longer text, Dynamic Type) never ends up on an obstacle.
    func hostSizeDidChange() {
        guard !isAdjustingLayout,
              usesAutomaticPlacement,
              let token = currentToken,
              banner.isAlive(token),
              banner.currentState(for: token)?.variant == .alternate
        else { return }

        refreshPosition(animated: true)
    }

    // MARK: - Internal Helpers

    private func clear() {
        currentToken = nil
        resolveHandler = nil
        standardPayloadSnapshot = nil
        lastPlacementAnchor = nil
        usesAutomaticPlacement = false
        compactRegularSize = nil
        stopTrackingObstacles()
        if banner.hostSizeObserver === self {
            banner.hostSizeObserver = nil
        }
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

        isAdjustingLayout = true
        defer { isAdjustingLayout = false }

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

        isAdjustingLayout = true
        defer { isAdjustingLayout = false }

        state.variant = .standard
        state.isCompact = false
        lastPlacementAnchor = nil
        usesAutomaticPlacement = false
        compactRegularSize = nil
        stopTrackingObstacles()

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
    ///
    /// With a `compactPayloadUpdate`, switches to compact mode when no spot
    /// is free at the regular size, and back when the regular size fits again.
    private func targetPoint(for resolution: VariantResolution, token: Int) -> CGPoint? {
        if let point = resolution.targetPoint {
            usesAutomaticPlacement = false
            stopTrackingObstacles()
            return point
        }
        guard let placement = resolution.placement,
              let state = banner.currentState(for: token),
              let hostView = banner.currentHostView(for: token),
              let window = hostView.window
        else {
            return nil
        }

        usesAutomaticPlacement = true
        startTrackingObstacles()

        let wasAdjusting = isAdjustingLayout
        isAdjustingLayout = true
        defer { isAdjustingLayout = wasAdjusting }

        // Leave compact mode as soon as the regular size fits again.
        if state.isCompact, let regularSize = compactRegularSize {
            if solve(placement, size: regularSize, in: window).isFree {
                state.isCompact = false
                compactRegularSize = nil
                if let update = resolution.payloadUpdate {
                    banner.update(payload: update, for: token)
                }
                banner.requestRelayout(animated: false)
            }
        }

        // Make sure the size reflects any payload update just applied.
        window.layoutIfNeeded()
        var result = solve(placement, size: hostView.bounds.size, in: window)

        // Nothing free at the regular size: try the compact payload.
        if !result.isFree, !state.isCompact, let compact = resolution.compactPayloadUpdate {
            compactRegularSize = hostView.bounds.size
            state.isCompact = true
            banner.update(payload: compact, for: token)
            banner.requestRelayout(animated: false)
            window.layoutIfNeeded()
            result = solve(placement, size: hostView.bounds.size, in: window)
        }

        lastPlacementAnchor = result.anchor
        return result.center
    }

    private func solve(
        _ placement: LucidBannerPlacement,
        size: CGSize,
        in window: UIWindow
    ) -> LucidBannerPlacement.Resolution {
        let obstacles = LucidBannerObstacles.frames(in: banner.windowScene, convertedTo: window)
        lastObstacleFrames = obstacles
        return placement.resolve(
            bannerSize: size,
            safeFrame: window.bounds.inset(by: window.safeAreaInsets),
            obstacles: obstacles,
            previous: lastPlacementAnchor
        )
    }

    // MARK: - Obstacle Tracking

    // Some bars change their frame without any notification: on iOS 26 a
    // tab bar with `tabBarMinimizeBehavior` collapses while the user
    // scrolls and expands again later. A pill placed above the full bar
    // would float over content, and a pill placed above the collapsed bar
    // would end up on top of it once it expands. While the pill is visible,
    // a light timer compares the obstacle frames with the ones used for
    // the last placement and re-places the pill when they change.

    private func startTrackingObstacles() {
        guard obstacleTimer == nil else { return }

        let timer = Timer(timeInterval: Self.obstacleCheckInterval, repeats: true) { [weak self] timer in
            // The coordinator is gone: stop polling.
            guard let self else {
                timer.invalidate()
                return
            }
            // Scheduled on the main run loop, so this runs on the main thread.
            MainActor.assumeIsolated {
                self.checkObstacles()
            }
        }
        // `.common` keeps the timer firing while a scroll view is tracking,
        // which is exactly when a tab bar minimizes.
        RunLoop.main.add(timer, forMode: .common)
        obstacleTimer = timer
    }

    private func stopTrackingObstacles() {
        obstacleTimer?.invalidate()
        obstacleTimer = nil
        lastObstacleFrames = []
    }

    private func checkObstacles() {
        guard usesAutomaticPlacement,
              !isAdjustingLayout,
              let token = currentToken,
              banner.isAlive(token),
              banner.currentState(for: token)?.variant == .alternate,
              let window = banner.currentHostView(for: token)?.window
        else {
            stopTrackingObstacles()
            return
        }

        let frames = LucidBannerObstacles.frames(in: banner.windowScene, convertedTo: window)
        guard Self.obstaclesChanged(from: lastObstacleFrames, to: frames) else { return }

        refreshPosition(animated: true)
    }

    /// Whether two obstacle lists differ by more than half a point,
    /// so sub-pixel noise does not trigger a re-placement.
    nonisolated static func obstaclesChanged(from old: [CGRect], to new: [CGRect]) -> Bool {
        guard old.count == new.count else { return true }
        let tolerance: CGFloat = 0.5
        for (a, b) in zip(old, new) {
            if abs(a.minX - b.minX) > tolerance || abs(a.minY - b.minY) > tolerance ||
                abs(a.width - b.width) > tolerance || abs(a.height - b.height) > tolerance {
                return true
            }
        }
        return false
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
