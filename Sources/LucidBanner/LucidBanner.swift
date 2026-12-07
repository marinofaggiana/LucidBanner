//
//  LucidBanner
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  LucidBanner is a deterministic, scene-aware banner presentation system
//  built on top of SwiftUI and UIKit.
//
//  It provides animated, interruptible, and queueable in-app notifications
//  presented above the entire application UI using a dedicated UIWindow.
//  Only one banner may be visible at any time within a single scene
//  handled through an explicit queue and show policy.
//
//  LucidBanner is intentionally not a view framework.
//  SwiftUI views are passive renderers fed by a single shared state object.
//  All lifecycle, timing, interaction, and animation logic lives here.
//
//  Responsibilities:
//  - Own the full banner lifecycle (show, update, dismiss).
//  - Coordinate animations and layout transitions.
//  - Enforce token safety across async operations.
//  - Manage interaction modes (blocking, passthrough, dragging).
//  - Guarantee MainActor execution for all UI mutations.
//
//  Invariants:
//  - At most one banner window exists per UIWindowScene.
//  - A banner is uniquely identified by a token.
//  - Updates never apply to stale banners.
//  - SwiftUI content contains no presentation logic.
//
//

import SwiftUI
import UIKit

/// Global coordinator and state machine responsible for presenting,
/// updating, and dismissing Lucid banners.
///
/// `LucidBanner` owns the entire control flow of banner presentation.
/// It enforces strict sequencing, token validation, and animation safety.
///
/// SwiftUI views rendered by LucidBanner are pure functions of state.
/// They never initiate transitions or side effects.
@MainActor
public final class LucidBanner: NSObject, UIGestureRecognizerDelegate {
    /// Policy describing how a new banner request is handled when
    /// another banner is already visible or transitioning.
    public enum ShowPolicy: Sendable {

        /// Immediately dismisses the current banner and replaces it.
        /// Any queued banners are dropped.
        case replace

        /// Enqueues the new banner and presents it after the current
        /// banner has fully dismissed.
        case enqueue

        /// Ignores the new request if a banner is already active.
        case drop
    }

    /// Visual animation style applied to the banner icon.
    ///
    /// These values are interpreted by SwiftUI content only.
    /// They do not affect layout, gestures, or lifecycle.
    public enum LucidBannerAnimationStyle {
        case none
        case rotate
        case pulse
        case pulsebyLayer
        case drawOn
        case breathe
        case bounce
        case wiggle
        case scale
        case scaleUpbyLayer
        case variableColor
    }

    /// Vertical placement of the banner inside the window.
    ///
    /// This value influences:
    /// - Auto Layout constraints
    /// - Presentation animation direction
    /// - Swipe-to-dismiss semantics
    public enum VerticalPosition {
        case top
        case center
        case bottom
    }

    /// Describes how a LucidBanner is positioned and constrained
    /// along the horizontal axis within its hosting window.
    ///
    /// The horizontal layout defines the banner’s relationship
    /// to the window edges or center, independently from its
    /// visual variant or content.
    public enum HorizontalLayout: Equatable {
        /// Stretches the banner across the available horizontal space.
        ///
        /// The banner is constrained using leading and trailing anchors
        /// relative to the window (or safe area), with symmetric margins.
        ///
        /// This layout produces a flexible, full-width banner whose
        /// final width adapts to the window size.
        case stretch(margins: CGFloat)

        /// Centers the banner horizontally with a fixed width.
        ///
        /// The banner is constrained using a centerX anchor and an
        /// explicit width constraint, producing a floating, object-like
        /// presentation independent of the window edges.
        case centered(width: CGFloat)

        /// Anchors the banner to the leading edge with a fixed width.
        ///
        /// The banner is positioned relative to the leading edge of the
        /// window (or safe area) and given a fixed width. An optional
        /// offset may be used to introduce additional horizontal spacing.
        case leading(width: CGFloat, offset: CGFloat = 0)

        /// Anchors the banner to the trailing edge with a fixed width.
        ///
        /// The banner is positioned relative to the trailing edge of the
        /// window (or safe area) and given a fixed width. An optional
        /// offset may be used to introduce additional horizontal spacing.
        case trailing(width: CGFloat, offset: CGFloat = 0)
    }

    /// Defines how the banner animates when appearing and disappearing.
    ///
    /// PresentationStyle controls only the transition animation.
    /// It does not affect layout, interaction, or positioning.
    public enum PresentationStyle: Equatable {
        /// Automatically selects a style based on vertical position.
        case automatic

        /// Slides vertically from outside the window bounds.
        case slide

        /// Scales with a subtle zoom-in effect.
        case scale

        /// Fades without positional or scale transformation.
        case fade
    }

    /// Internal representation of a queued banner request.
    ///
    /// PendingShow encapsulates configuration and content
    /// without instantiating any UI.
    private struct PendingShow {
        let payload: LucidBannerPayload
        let onTap: ((_ token: Int?, _ stage: LucidBanner.Stage?) -> Void)?
        let viewUI: (LucidBannerState) -> AnyView
    }

    /// Factory producing the SwiftUI content for the active banner.
    ///
    /// The factory is rebound per banner, but always receives
    /// the same shared `LucidBannerState` instance.
    private var contentView: ((LucidBannerState) -> AnyView)?

    // MARK: - Window & Hosting Infrastructure

    /// Scene where the banner window is attached.
    private var scene: UIWindowScene

    /// Public windows Scene
    public var windowScene: UIWindowScene {
        scene
    }

    /// Whether touches outside the banner are blocked.
    private var blocksTouches = false

    /// Dedicated UIWindow hosting the banner.
    private var window: LucidBannerWindow?

    /// Coordinator notified when the host view size changes, so an
    /// automatically placed alternate variant can be re-placed.
    weak var hostSizeObserver: LucidBannerVariantCoordinator?

    /// Last host size reported to `hostSizeObserver`.
    private var lastReportedHostSize: CGSize = .zero

    /// Hosting controller wrapping SwiftUI content.
    private var hostController: UIHostingController<AnyView>?

    /// Optional dimming scrim used when touches are blocked.
    private weak var scrimView: UIControl?

    /// Root container view hosting the banner.
    private weak var rootView: UIView?

    // MARK: - Lifecycle State

    /// Lifecycle phase of the active banner. See `LucidBannerPhase`.
    private var phase: LucidBannerPhase = .idle

    /// A dismiss was requested while `presenting`; it runs when the animation ends.
    private var dismissAfterPresentation = false

    /// A layout pass was requested during an animation; it runs when the animation ends.
    private var pendingRelayout = false

    /// Auto-dismiss scheduling task.
    private var dismissTimer: Task<Void, Never>?

    /// Invalidates callbacks belonging to an earlier presentation.
    private var presentationID = UUID()
    private var layoutTask: Task<Void, Never>?

    /// Completion handlers waiting for the current banner to fully dismiss.
    private var pendingDismissCompletions: [() -> Void] = []

    private var presentationStyle: PresentationStyle = .automatic

    // MARK: - Layout State

    /// Height constraint stabilizing banner layout.
    private var heightConstraint: NSLayoutConstraint?

    /// Active horizontal layout constraints.
    ///
    /// These constraints are derived from `horizontalLayout`
    /// and are replaced wholesale on each layout pass.
    private var horizontalConstraints: [NSLayoutConstraint] = []
    private var verticalConstraints: [NSLayoutConstraint] = []

    /// Minimum allowed banner height.
    private let minHeight: CGFloat = 44

    /// Requested vertical position.
    private var vPosition: VerticalPosition = .top

    /// Effective vertical position used during presentation.
    private var presentedVPosition: VerticalPosition = .top

    /// Horizontal layout intent applied to the banner.
    private var horizontalLayout: HorizontalLayout = .stretch(margins: 12)

    /// Whether this banner respects the window safe area.
    private var respectsSafeArea: Bool = true

    /// Vertical margin applied relative to the chosen vertical position.
    private var verticalMargin: CGFloat = 0

    // MARK: - Queue & Tokens

    /// Token generation, active token, and FIFO queue of pending requests.
    private var requests = LucidBannerQueue<PendingShow>()

    /// Token identifying the currently active banner.
    private var activeToken: Int? {
        requests.activeToken
    }

    // MARK: - Gestures & Interaction

    /// Time threshold after which gestures are enabled.
    private var interactionUnlockTime: CFTimeInterval = 0

    /// Pan gesture used for dragging or swipe-to-dismiss.
    private weak var panGestureRef: UIPanGestureRecognizer?

    /// Starting transform used for incremental dragging.
    private var dragStartTransform: CGAffineTransform = .identity

    /// Shared observable state injected into SwiftUI.
    ///
    /// This is the single source of truth for UI rendering.
    let state = LucidBannerState(payload: LucidBannerPayload())

    // MARK: - Interaction Configuration

    /// Enables swipe-to-dismiss interaction.
    private var swipeToDismiss = false

    /// Delay after which the banner auto-dismisses.
    private var autoDismissAfter: TimeInterval = 0

    /// Enables free dragging of the banner.
    private var draggable: Bool = false

    // MARK: - Callbacks

    /// Tap callback associated with the active banner.
    private var onTap: ((_ token: Int?, _ stage: LucidBanner.Stage?) -> Void)?

    // MARK: - Initialization

    /// Initializes a scene-scoped LucidBanner coordinator.
    ///
    /// This initializer binds the banner engine to a specific `UIWindowScene`.
    /// The banner instance becomes exclusively responsible for presenting
    /// and managing overlay content within that scene.
    ///
    /// In multi-window environments (e.g. iPad), each scene must own its
    /// own LucidBanner instance to guarantee:
    /// - Isolation of presentation state
    /// - Independent token spaces
    /// - Independent banner queues
    /// - Correct lifecycle handling when a scene deactivates or enters background
    ///
    /// The banner will observe lifecycle notifications for the provided scene
    /// and automatically dismiss active overlays when the scene transitions
    /// out of the foreground.
    ///
    /// - Parameter scene: The UIWindowScene that owns and hosts this banner.
    init(scene: UIWindowScene) {
        self.scene = scene
        super.init()

        // Observe this scene only: in multi-window environments another
        // scene going to the background must not reset this banner.
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(sceneDidEnterBackground),
            name: UIScene.didEnterBackgroundNotification,
            object: scene
        )
    }

    // MARK: - Scene Lifecycle

    /// Handles backgrounding of the owning scene.
    ///
    /// When the scene enters the background, any visible banner is
    /// immediately dismissed without animation and all transient
    /// UI resources are released.
    ///
    /// This guarantees that no UIWindow or animation survives
    /// background suspension.
    @objc private func sceneDidEnterBackground() {
        Task { @MainActor in
            dismissAll(animated: false)
        }
    }

    /// Whether the owning scene is on screen and can present a banner.
    ///
    /// `.foregroundInactive` is accepted on purpose: on iPad (Split View,
    /// Stage Manager) a visible scene without focus is inactive, and scenes
    /// are briefly inactive during launch and transient system overlays.
    private var isSceneInForeground: Bool {
        switch scene.activationState {
        case .foregroundActive, .foregroundInactive:
            return true
        default:
            return false
        }
    }

    // MARK: - Public API: Presentation

    /// Presents a new banner using the provided configuration and content.
    ///
    /// This method is the primary entry point for banner presentation.
    /// Each invocation generates a unique token identifying the banner.
    ///
    /// If another banner is already active, the behavior depends on
    /// the selected `ShowPolicy`.
    ///
    /// - Parameters:
    ///   - scene: The target UIWindowScene where the banner window is attached.
    ///   - payload: Describes content, appearance, interaction, and timing.
    ///   - policy: Strategy applied when another banner is already visible.
    ///   - onTap: Optional tap handler receiving the banner token and stage.
    ///   - content: SwiftUI view builder rendering the banner body.
    ///
    /// - Returns: A token uniquely identifying the banner request.
    @discardableResult
    public func show<Content: View>(
        payload: LucidBannerPayload,
        policy: ShowPolicy = .enqueue,
        onTap: ((_ token: Int?, _ stage: LucidBanner.Stage?) -> Void)? = nil,
        @ViewBuilder content: @escaping (LucidBannerState) -> Content
    ) -> Int {

        // Generate a new token up front for deterministic tracking.
        let newToken = requests.makeToken()

        if !isSceneInForeground {
            // The scene is in the background: there is nothing to present on.
            // The request is dropped; the returned token never becomes alive.
            // Any visible banner was already torn down by `sceneDidEnterBackground`.
            return newToken
        }

        // Bind SwiftUI content to the shared state.
        let viewFactory: (LucidBannerState) -> AnyView = {
            AnyView(content($0))
        }

        let pending = PendingShow(
            payload: payload,
            onTap: onTap,
            viewUI: viewFactory
        )

        // Apply the show policy. With `.drop` the new token is returned even
        // though it never becomes alive, so the caller cannot accidentally
        // update or dismiss a banner it does not own.
        switch requests.submit(pending, token: newToken, policy: policy, isBusy: phase.isBusy) {
        case .present:
            presentedVPosition = payload.vPosition
            applyPending(pending)
            startShow(with: pending.viewUI)

        case .replace:
            dismiss()

        case .enqueued, .dropped:
            break
        }

        return newToken
    }

    // MARK: - Public API: Updates

    /// Updates the currently visible banner.
    ///
    /// Updates are applied incrementally: only non-`nil` fields
    /// in the update payload are mutated.
    ///
    /// If a token is provided, the update is ignored unless it
    /// matches the active banner.
    ///
    /// Some updates may trigger a layout re-measure or
    /// reschedule auto-dismiss.
    ///
    /// - Parameters:
    ///   - payload: Partial payload describing the updates.
    ///   - token: Optional token to restrict the update.
    public func update(payload update: LucidBannerPayload.Update, for token: Int? = nil) {
        guard window != nil,
              requests.matchesActive(token) else {
            return
        }

        var shouldRescheduleAutoDismiss = false

        // Snapshot before merge (semantic diff reference)
        let oldPayload = state.payload

        // Merge (single source of truth)
        let mergeResult = update.merge(into: &state.payload)
        let newPayload = state.payload

        guard let window else { return }

        // Interaction Resolution

        let wantsBlocksTouches = newPayload.blocksTouches
        let wantsSwipeToDismiss = newPayload.swipeToDismiss
        let wantsDraggable = newPayload.draggable

        // Apply blocking changes

        if oldPayload.blocksTouches != wantsBlocksTouches {
            blocksTouches = wantsBlocksTouches

            window.isPassthrough = !blocksTouches
            window.accessibilityViewIsModal = blocksTouches

            scrimView?.isUserInteractionEnabled = blocksTouches
            scrimView?.backgroundColor = UIColor.black.withAlphaComponent(
                blocksTouches ? 0.08 : 0.0
            )
        }

        // Resolve effective interaction modes

        let effectiveSwipeToDismiss = !blocksTouches && wantsSwipeToDismiss
        let effectiveDraggable = !blocksTouches && wantsDraggable

        if swipeToDismiss != effectiveSwipeToDismiss {
            ensurePanGestureInstalled()
            swipeToDismiss = effectiveSwipeToDismiss
        }

        if draggable != effectiveDraggable {
            ensurePanGestureInstalled()
            draggable = effectiveDraggable
        }

        // Enable or disable pan gesture deterministically
        panGestureRef?.isEnabled = swipeToDismiss || draggable

        // Layout State

        if oldPayload.presentationStyle != newPayload.presentationStyle {
            presentationStyle = newPayload.presentationStyle
        }

        if oldPayload.vPosition != newPayload.vPosition {
            vPosition = newPayload.vPosition
            presentedVPosition = newPayload.vPosition
        }

        if oldPayload.verticalMargin != newPayload.verticalMargin {
            verticalMargin = newPayload.verticalMargin
        }

        if oldPayload.horizontalLayout != newPayload.horizontalLayout {
            horizontalLayout = newPayload.horizontalLayout

            if let hostView = hostController?.view,
               let root = rootView {
                applyHorizontalLayoutConstraints(hostView: hostView, root: root)
            }
        }

        if let newValue = update.respectsSafeArea,
           newValue != respectsSafeArea {

            respectsSafeArea = newValue

            if let hostView = hostController?.view,
               let root = rootView {

                applyVerticalPositionConstraints(hostView: hostView, root: root)
                applyHorizontalLayoutConstraints(hostView: hostView, root: root)

                if phase.isTransitioning {
                    pendingRelayout = true
                } else {
                    remeasure(animated: true)
                }
            }
        }

        // Timing

        if oldPayload.autoDismissAfter != newPayload.autoDismissAfter {
            autoDismissAfter = newPayload.autoDismissAfter
            shouldRescheduleAutoDismiss = newPayload.autoDismissAfter > 0

            if !shouldRescheduleAutoDismiss {
                dismissTimer?.cancel()
                dismissTimer = nil
            }
        }

        if oldPayload.vPosition != newPayload.vPosition ||
            oldPayload.verticalMargin != newPayload.verticalMargin {
            if let hostView = hostController?.view, let root = rootView {
                applyVerticalPositionConstraints(hostView: hostView, root: root)
            }
        }

        // Layout Pass

        if mergeResult.needsRelayout {
            if phase.isTransitioning {
                pendingRelayout = true
            } else {
                remeasure(animated: true)
            }
        } else {
            UIView.performWithoutAnimation {
                window.layoutIfNeeded()
            }
            reportHostSizeIfChanged()
        }

        // Auto-dismiss

        if shouldRescheduleAutoDismiss {
            scheduleAutoDismiss()
        }

        // Accessibility
        //
        // Announce only meaningful transitions of a banner already on screen:
        // a stage change (e.g. progress → success/error) or the banner becoming
        // blocking. Plain text or progress updates are not announced, so frequent
        // updates (counters, percentages) do not flood VoiceOver.
        // While animating in, the presentation completion announces instead.
        if !phase.isTransitioning {
            let becameBlocking = !oldPayload.blocksTouches && newPayload.blocksTouches
            if becameBlocking || mergeResult.stageChanged {
                announceForAccessibility(movingFocus: becameBlocking)
            }
        }
    }

    // MARK: - Public API: Positioning & Inspection

    /// Translates the banner so that its visual center matches the given
    /// point in window coordinates.
    ///
    /// The movement is applied as a delta transform on top of the current
    /// transform, preserving any active drag offset. The target is clamped
    /// so the whole banner stays inside the safe area.
    ///
    /// - Parameters:
    ///   - x: Target X coordinate in window space.
    ///   - y: Target Y coordinate in window space.
    ///   - token: Optional token restricting the operation.
    ///   - animated: Whether the movement is animated.
    public func move(toX x: CGFloat, y: CGFloat, for token: Int? = nil, animated: Bool = true) {
        guard window != nil, requests.matchesActive(token) else { return }
        guard let window, let hostView = hostController?.view else { return }

        let frameInWindow = hostView.convert(hostView.bounds, to: window)
        let currentCenter = CGPoint(x: frameInWindow.midX, y: frameInWindow.midY)

        let dx = x - currentCenter.x
        let dy = y - currentCenter.y

        let targetTransform = clampedToSafeArea(
            hostView.transform.translatedBy(x: dx, y: dy),
            hostView: hostView
        )

        let animations = {
            hostView.transform = targetTransform
        }

        if animated {
            animateReposition(animations)
        } else {
            animations()
        }
    }

    /// Resets any custom transform applied to the banner, restoring the
    /// position defined exclusively by Auto Layout.
    ///
    /// - Parameters:
    ///   - token: Optional token restricting the operation.
    ///   - animated: Whether the reset is animated.
    public func resetPosition(for token: Int? = nil, animated: Bool = true) {
        guard window != nil, requests.matchesActive(token) else { return }
        guard let hostView = hostController?.view else { return }

        let animations = {
            hostView.transform = .identity
        }

        if animated {
            animateReposition(animations)
        } else {
            animations()
        }
    }

    /// Animation used to move the banner to a new position.
    ///
    /// Critically damped: the banner settles on its target without
    /// overshooting, so a repositioned (e.g. minimized) banner does not
    /// visibly bounce when it lands.
    private func animateReposition(_ animations: @escaping () -> Void) {
        UIView.animate(
            withDuration: 0.3,
            delay: 0,
            usingSpringWithDamping: 1,
            initialSpringVelocity: 0,
            options: [.beginFromCurrentState, .allowUserInteraction],
            animations: animations
        )
    }

    /// Returns the current banner frame in window coordinates,
    /// including any active transform.
    ///
    /// - Parameter token: Optional token validation.
    /// - Returns: The banner frame, or `nil` if not visible.
    public func currentFrameInWindow(for token: Int? = nil) -> CGRect? {
        guard window != nil, requests.matchesActive(token) else { return nil }
        guard let window, let hostView = hostController?.view else { return nil }
        return hostView.convert(hostView.bounds, to: window)
    }

    /// Returns the underlying UIKit host view of the active banner.
    ///
    /// Intended for advanced integrations requiring direct access
    /// to transforms or layer properties.
    public func currentHostView(for token: Int? = nil) -> UIView? {
        guard requests.matchesActive(token) else { return nil }
        return hostController?.view
    }

    /// Enables or disables drag-related gestures for the active banner.
    ///
    /// - Parameters:
    ///   - isEnabled: Whether dragging is allowed.
    ///   - token: Optional token validation.
    public func setDraggingEnabled(_ isEnabled: Bool, for token: Int? = nil) {
        guard window != nil, requests.matchesActive(token) else { return }
        panGestureRef?.isEnabled = isEnabled
    }

    /// Requests a full re-measure of the banner content.
    ///
    /// This is useful after external SwiftUI changes that affect
    /// intrinsic content size.
    public func requestRelayout(animated: Bool) {
        guard window != nil else { return }
        if phase.isTransitioning {
            pendingRelayout = true
        } else {
            remeasure(animated: animated)
        }
    }

    /// Returns whether the provided token identifies the currently
    /// visible banner.
    public func isAlive(_ token: Int?) -> Bool {
        token == activeToken && window != nil
    }

    /// Returns the shared banner state for the active token.
    ///
    /// This method never exposes state for stale or queued banners.
    public func currentState(for token: Int) -> LucidBannerState? {
        guard activeToken == token else { return nil }
        return state
    }

    // MARK: - Public API: Dismissal

    /// Dismisses a banner and starts the next queued banner, if any.
    ///
    /// - When `token` is `nil`, the active banner is dismissed, whoever owns it.
    /// - When `token` identifies the active banner, it is dismissed.
    /// - When `token` identifies a queued banner, it is removed from the queue
    ///   without affecting the active one.
    /// - When `token` is stale (already dismissed, dropped, or unknown),
    ///   nothing is dismissed.
    ///
    /// Pass the token returned by `show(...)` whenever possible, so a caller
    /// never dismisses a banner presented by someone else.
    ///
    /// If a dismissal is already in progress, the completion is queued
    /// and executed when the current dismissal finishes. In the queued and
    /// stale cases the completion runs immediately.
    public func dismiss(for token: Int? = nil, completion: (() -> Void)? = nil) {
        if let token, requests.status(of: token) != .active {
            requests.remove(token: token)
            completion?()
            return
        }

        if let completion {
            pendingDismissCompletions.append(completion)
        }

        dismissTimer?.cancel()
        dismissTimer = nil

        switch phase {
        case .presenting:
            dismissAfterPresentation = true
            return
        case .dismissing:
            return
        case .idle, .visible:
            break
        }

        guard let window, let hostView = hostController?.view else {
            tearDownPresentation()
            let completions = takeDismissCompletions()
            completions.forEach { $0() }
            return
        }

        let presentationID = self.presentationID
        dismissAfterPresentation = false
        phase = .dismissing

        hostView.isUserInteractionEnabled = false
        panGestureRef?.isEnabled = false

        let resolvedStyle: PresentationStyle = {
            if presentationStyle == .automatic {
                switch presentedVPosition {
                case .center: return .scale
                case .top, .bottom: return .slide
                }
            }
            return presentationStyle
        }()

        UIView.animate(
            withDuration: 0.35,
            delay: 0,
            options: [.curveEaseIn, .beginFromCurrentState]
        ) {
            hostView.alpha = 0

            switch resolvedStyle {

            case .slide:
                let offsetY: CGFloat = {
                    switch self.presentedVPosition {
                    case .top:
                        return -window.bounds.height
                    case .bottom:
                        return window.bounds.height
                    case .center:
                        return -hostView.bounds.height - 40
                    }
                }()

                hostView.transform = CGAffineTransform(
                    translationX: 0,
                    y: offsetY
                )

            case .scale:
                hostView.transform = CGAffineTransform(scaleX: 0.9, y: 0.9)

            case .fade:
                hostView.transform = .identity

            default:
                break
            }

            hostView.layer.shadowOpacity = 0
            window.layoutIfNeeded()

        } completion: { _ in
            guard self.presentationID == presentationID, self.window === window else { return }
            self.tearDownPresentation()
            let completions = self.takeDismissCompletions()
            self.dequeueAndStartIfNeeded()
            completions.forEach { $0() }
        }
    }

    /// Async variant of `dismiss(for:completion:)`.
    public func dismissAsync(for token: Int? = nil) async {
        await withCheckedContinuation { continuation in
            dismiss(for: token) { continuation.resume() }
        }
    }

    /// Dismisses the active banner after a delay.
    ///
    /// If another banner becomes active before the delay expires,
    /// the dismissal is ignored. Completion also runs when the delay is cancelled.
    ///
    /// When `token` is provided and does not identify the active banner,
    /// nothing is scheduled and the completion runs immediately.
    public func dismiss(after seconds: TimeInterval, for token: Int? = nil, completion: (() -> Void)? = nil) {
        if let token, token != activeToken {
            completion?()
            return
        }

        dismissTimer?.cancel()

        dismissTimer = nil
        guard seconds.isFinite, seconds > 0 else {
            dismiss(completion: completion)
            return
        }
        guard let tokenAtSchedule = activeToken, window != nil else {
            completion?()
            return
        }
        let presentationID = self.presentationID

        dismissTimer = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(seconds))
                try Task.checkCancellation()
            } catch {
                completion?()
                return
            }
            guard let self, self.activeToken == tokenAtSchedule,
                  self.presentationID == presentationID else {
                completion?()
                return
            }
            self.dismissTimer = nil
            self.dismiss(completion: completion)
        }
    }

    /// Async variant of delayed dismissal.
    public func dismissAsync(after seconds: TimeInterval, for token: Int? = nil) async {
        await withCheckedContinuation { continuation in
            dismiss(after: seconds, for: token) { continuation.resume() }
        }
    }

    /// Immediately dismisses all banners and clears the queue.
    ///
    /// This is a hard reset of the banner system.
    public func dismissAll(animated: Bool = true, completion: (() -> Void)? = nil) {
        requests.removeAll()
        dismissTimer?.cancel()
        dismissTimer = nil
        layoutTask?.cancel()
        layoutTask = nil
        presentationID = UUID()
        let resetID = presentationID
        dismissAfterPresentation = false
        pendingRelayout = false

        if let completion {
            pendingDismissCompletions.append(completion)
        }
        guard let window else {
            tearDownPresentation()
            let completions = takeDismissCompletions()
            completions.forEach { $0() }
            return
        }

        phase = .dismissing
        window.onLayoutChange = nil
        window.layer.removeAllAnimations()
        hostController?.view.layer.removeAllAnimations()
        hostController?.view.isUserInteractionEnabled = false
        panGestureRef?.isEnabled = false

        let finalize = {
            guard self.presentationID == resetID, self.window === window else { return }
            self.tearDownPresentation()
            let completions = self.takeDismissCompletions()
            self.dequeueAndStartIfNeeded()
            completions.forEach { $0() }
        }

        if animated {
            UIView.animate(withDuration: 0.20, animations: { window.alpha = 0 }) { _ in finalize() }
        } else {
            finalize()
        }
    }

    private func takeDismissCompletions() -> [() -> Void] {
        let completions = pendingDismissCompletions
        pendingDismissCompletions.removeAll()
        return completions
    }

    private func tearDownPresentation() {
        presentationID = UUID()
        dismissTimer?.cancel()
        dismissTimer = nil
        layoutTask?.cancel()
        layoutTask = nil
        window?.onLayoutChange = nil
        window?.isHidden = true
        window?.rootViewController = nil
        NSLayoutConstraint.deactivate(horizontalConstraints + verticalConstraints)
        horizontalConstraints.removeAll()
        verticalConstraints.removeAll()
        heightConstraint?.isActive = false
        heightConstraint = nil
        hostController = nil
        window = nil
        rootView = nil
        scrimView = nil
        panGestureRef = nil
        contentView = nil
        onTap = nil
        requests.clearActive()
        phase = .idle
        dismissAfterPresentation = false
        pendingRelayout = false
        blocksTouches = false
        swipeToDismiss = false
        draggable = false
    }

    public func setRespectsSafeArea(_ value: Bool, for token: Int? = nil, animated: Bool = true) {
        guard window != nil,
              requests.matchesActive(token),
              value != respectsSafeArea else { return }

        respectsSafeArea = value
        state.payload.respectsSafeArea = value

        if let hostView = hostController?.view,
           let root = rootView {
            applyVerticalPositionConstraints(hostView: hostView, root: root)
            applyHorizontalLayoutConstraints(hostView: hostView, root: root)
            requestRelayout(animated: animated)
        }
    }

    // MARK: - Internals: Presentation Pipeline

    /// Starts the presentation pipeline for the provided SwiftUI content factory.
    ///
    /// This method transitions the coordinator into the "animating in" phase,
    /// binds the active `contentView`, attaches the banner window, and schedules
    /// auto-dismiss if configured.
    ///
    /// Contract:
    /// - Assumes `applyPending(_:)` has already populated all per-banner configuration.
    /// - Moves the lifecycle to `.presenting`.
    /// - Creates window/UI synchronously on the MainActor.
    /// - Auto-dismiss is token-safe and will not affect future banners.
    private func startShow(with viewUI: @escaping (LucidBannerState) -> AnyView) {
        presentationID = UUID()
        phase = .presenting
        dismissAfterPresentation = false
        pendingRelayout = false
        contentView = viewUI

        attachWindowAndPresent()
        scheduleAutoDismiss()
    }

    // MARK: - Internals: Queue & Presentation

    /// Applies a queued banner configuration to internal state
    /// before presentation.
    private func applyPending(_ p: PendingShow) {
        state.variant = .standard
        state.isCompact = false
        state.payload = p.payload

        presentationStyle = p.payload.presentationStyle
        vPosition = p.payload.vPosition
        verticalMargin = p.payload.verticalMargin
        horizontalLayout = p.payload.horizontalLayout
        respectsSafeArea = p.payload.respectsSafeArea

        autoDismissAfter = p.payload.autoDismissAfter
        blocksTouches = p.payload.blocksTouches
        draggable = p.payload.draggable && !p.payload.blocksTouches
        swipeToDismiss = p.payload.blocksTouches ? false : p.payload.swipeToDismiss

        onTap = p.onTap
    }

    /// Dequeues and presents the next banner, if possible.
    private func dequeueAndStartIfNeeded() {
        guard phase == .idle else { return }
        guard isSceneInForeground else {
            requests.removeAll()
            return
        }
        guard let next = requests.activateNext()?.element else { return }

        presentedVPosition = next.payload.vPosition

        applyPending(next)
        startShow(with: next.viewUI)
    }

    // MARK: - Internals: Window Attachment & Layout

    /// Attaches the banner window and presents the SwiftUI content.
    ///
    /// This method bridges the banner state machine with UIKit.
    /// It creates the UIWindow, installs the hosting controller,
    /// applies layout constraints, and runs the presentation animation.
    ///
    /// Must be called on the MainActor.
    private func attachWindowAndPresent() {
        // Window

        let window = LucidBannerWindow(windowScene: scene)
        window.windowLevel = .statusBar + 1
        window.backgroundColor = .clear
        window.isPassthrough = !blocksTouches
        window.accessibilityViewIsModal = blocksTouches

        // Root Container

        let root = UIView()
        root.backgroundColor = .clear
        self.rootView = root

        let rootViewController = UIViewController()
        rootViewController.view = root
        window.rootViewController = rootViewController

        // SwiftUI Hosting

        let content = contentView?(state) ?? AnyView(EmptyView())
        let host = UIHostingController(rootView: content)
        host.view.backgroundColor = .clear
        host.view.translatesAutoresizingMaskIntoConstraints = false

        rootViewController.addChild(host)
        root.addSubview(host.view)
        host.didMove(toParent: rootViewController)

        // Scrim (Touch Blocking)

        let scrim = UIControl()
        scrim.translatesAutoresizingMaskIntoConstraints = false
        scrim.backgroundColor = UIColor.black.withAlphaComponent(blocksTouches ? 0.08 : 0.0)
        scrim.isUserInteractionEnabled = blocksTouches
        self.scrimView = scrim

        root.insertSubview(scrim, belowSubview: host.view)

        NSLayoutConstraint.activate([
            scrim.topAnchor.constraint(equalTo: root.topAnchor),
            scrim.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            scrim.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            scrim.bottomAnchor.constraint(equalTo: root.bottomAnchor)
        ])

        // Layout Constraints

        applyVerticalPositionConstraints(hostView: host.view, root: root)

        applyHorizontalLayoutConstraints(hostView: host.view, root: root)

        // Gestures

        window.hitTargetView = host.view

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleBannerTap))
        tap.cancelsTouchesInView = false
        tap.delegate = self
        host.view.addGestureRecognizer(tap)

        // Accessibility
        //
        // The host view is deliberately NOT an accessibility element: that would
        // hide the SwiftUI content (texts, buttons) from VoiceOver behind a single
        // generic element. The content exposes its own elements instead, and a
        // VoiceOver double-tap on them still reaches the banner tap recognizer.
        host.view.isAccessibilityElement = false

        // Finalize References

        self.window = window
        self.hostController = host

        ensurePanGestureInstalled()
        panGestureRef?.isEnabled = swipeToDismiss || draggable

        // Layout Change Observation

        var lastBounds: CGRect?
        var lastInsets: UIEdgeInsets?
        window.onLayoutChange = { [weak self, weak window] in
            guard let self, let window, self.window === window else { return }
            guard lastBounds != window.bounds || lastInsets != window.safeAreaInsets else { return }
            lastBounds = window.bounds
            lastInsets = window.safeAreaInsets
            if self.phase.isTransitioning {
                self.pendingRelayout = true
            } else if self.layoutTask == nil {
                self.layoutTask = Task { @MainActor [weak self, weak window] in
                    guard !Task.isCancelled, let self, let window, self.window === window else { return }
                    self.layoutTask = nil
                    self.requestRelayout(animated: false)
                }
            }
        }

        // Presentation Animation
        presentedVPosition = vPosition
        interactionUnlockTime = CACurrentMediaTime() + 0.25

        // Show the window without making it key: the banner is an overlay and
        // must not steal key status (first responder, keyboard, keyWindow lookups)
        // from the application's own window.
        window.isHidden = false
        window.layoutIfNeeded()

        root.layoutIfNeeded()
        host.view.layoutIfNeeded()

        host.view.alpha = 0

        let style: PresentationStyle = {
            if presentationStyle == .automatic {
                switch vPosition {
                case .center: return .scale
                case .top, .bottom: return .slide
                }
            }
            return presentationStyle
        }()

        switch style {

        case .slide:
            switch vPosition {
            case .top:
                host.view.transform = CGAffineTransform(
                    translationX: 0,
                    y: -window.bounds.height
                )
            case .bottom:
                host.view.transform = CGAffineTransform(
                    translationX: 0,
                    y: window.bounds.height
                )
            case .center:
                host.view.transform = CGAffineTransform(
                    translationX: 0,
                    y: -host.view.bounds.height - 40
                )
            }

        case .scale:
            host.view.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)

        case .fade:
            host.view.transform = .identity

        default:
            break
        }

        let presentationID = self.presentationID
        UIView.animate(
            withDuration: 0.5,
            delay: 0,
            usingSpringWithDamping: 0.85,
            initialSpringVelocity: 0.5,
            options: [.curveEaseOut, .beginFromCurrentState]
        ) {
            host.view.alpha = 1
            host.view.transform = .identity
        } completion: { [weak self] _ in
            guard let self, self.presentationID == presentationID,
                  self.window === window else { return }

            self.phase = .visible

            // If a dismiss was requested while presenting, execute it now.
            if self.dismissAfterPresentation {
                self.dismiss()
                return
            }

            if self.pendingRelayout {
                self.pendingRelayout = false
                self.remeasure(animated: true)
            } else {
                self.remeasure(animated: false)
            }

            self.announceForAccessibility(movingFocus: self.blocksTouches)
        }
    }

    // MARK: - Internals: Accessibility

    /// Spoken summary of the banner, built from the payload texts.
    ///
    /// Returns `nil` when the payload carries no text (e.g. fully custom content).
    private var accessibilityAnnouncement: String? {
        let payload = state.payload
        let parts = [payload.title, payload.subtitle, payload.footnote].compactMap { $0 }
        return parts.joined(separator: ", ").trimmedNilIfEmpty
    }

    /// Informs VoiceOver about the banner.
    ///
    /// - Parameter movingFocus: When `true` (blocking banners, which behave as a
    ///   lightweight modal), VoiceOver focus moves into the banner so its content
    ///   and buttons are read and reachable. Otherwise the banner texts are
    ///   announced without moving focus away from what the user is doing.
    private func announceForAccessibility(movingFocus: Bool) {
        guard UIAccessibility.isVoiceOverRunning,
              let hostView = hostController?.view else { return }

        if movingFocus {
            UIAccessibility.post(notification: .screenChanged, argument: hostView)
        } else if let text = accessibilityAnnouncement {
            UIAccessibility.post(notification: .announcement, argument: text)
        }
    }

    private func applyHorizontalLayoutConstraints(hostView: UIView, root: UIView) {
        let guide = root.safeAreaLayoutGuide
        let useSafeArea = respectsSafeArea

        let leading = useSafeArea ? guide.leadingAnchor : root.leadingAnchor
        let trailing = useSafeArea ? guide.trailingAnchor : root.trailingAnchor

        horizontalConstraints.forEach { $0.isActive = false }
        horizontalConstraints.removeAll()

        switch horizontalLayout {

        case .stretch(let margins):
            let c1 = hostView.leadingAnchor.constraint(equalTo: leading, constant: margins)
            let c2 = hostView.trailingAnchor.constraint(equalTo: trailing, constant: -margins)
            horizontalConstraints = [c1, c2]

        case .centered(let width):
            let centerX = useSafeArea ? guide.centerXAnchor : root.centerXAnchor
            let c1 = hostView.centerXAnchor.constraint(equalTo: centerX)
            let c2 = hostView.widthAnchor.constraint(equalToConstant: width)
            horizontalConstraints = [c1, c2]

        case .leading(let width, let offset):
            let c1 = hostView.leadingAnchor.constraint(equalTo: leading, constant: offset)
            let c2 = hostView.widthAnchor.constraint(equalToConstant: width)
            horizontalConstraints = [c1, c2]

        case .trailing(let width, let offset):
            let c1 = hostView.trailingAnchor.constraint(equalTo: trailing, constant: -offset)
            let c2 = hostView.widthAnchor.constraint(equalToConstant: width)
            horizontalConstraints = [c1, c2]
        }

        NSLayoutConstraint.activate(horizontalConstraints)
        root.layoutIfNeeded()
    }

    private func applyVerticalPositionConstraints(hostView: UIView, root: UIView) {
        let guide = root.safeAreaLayoutGuide
        let useSafeArea = respectsSafeArea

        NSLayoutConstraint.deactivate(verticalConstraints)
        switch vPosition {
        case .top:
            verticalConstraints = [hostView.topAnchor.constraint(
                equalTo: useSafeArea ? guide.topAnchor : root.topAnchor,
                constant: verticalMargin
            )]
        case .center:
            verticalConstraints = [hostView.centerYAnchor.constraint(
                equalTo: useSafeArea ? guide.centerYAnchor : root.centerYAnchor
            )]
        case .bottom:
            verticalConstraints = [hostView.bottomAnchor.constraint(
                equalTo: useSafeArea ? guide.bottomAnchor : root.bottomAnchor,
                constant: -verticalMargin
            )]
        }
        NSLayoutConstraint.activate(verticalConstraints)
    }

    // MARK: - Internals: Layout Measurement

    /// Re-measures the SwiftUI content and stabilizes the banner height.
    ///
    /// This prevents vertical jumps when intrinsic content size changes.
    private func remeasure(animated: Bool = false) {
        guard let window,
              let hostView = hostController?.view else { return }

        let targetWidth = max(hostView.bounds.width, 1)

        // Let SwiftUI apply pending state changes while the height is still
        // constrained, so the live frame does not change here.
        hostView.invalidateIntrinsicContentSize()
        hostView.setNeedsLayout()
        hostView.layoutIfNeeded()

        // Release the height only for the measurement, with no layout pass in
        // between. Laying out without the constraint resized the banner to its
        // natural height for a moment, and the animated pass below then
        // stretched it back: a visible jitter on every content update, even
        // when the height did not change at all.
        heightConstraint?.isActive = false

        let targetSize = CGSize(
            width: targetWidth,
            height: UIView.layoutFittingCompressedSize.height
        )

        let fittingSize = hostView.systemLayoutSizeFitting(
            targetSize,
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )

        let newHeight = max(minHeight, fittingSize.height)

        let constraint = heightConstraint ?? hostView.heightAnchor.constraint(equalToConstant: newHeight)
        constraint.constant = newHeight
        constraint.isActive = true
        heightConstraint = constraint

        let animations = {
            window.layoutIfNeeded()

            // A size or safe-area change (rotation, Split View, taller
            // content) can push a dragged or moved banner off-screen.
            if self.phase == .visible, self.isTranslationOnly(hostView.transform) {
                hostView.transform = self.clampedToSafeArea(hostView.transform, hostView: hostView)
            }
        }

        if animated {
            UIView.animate(
                withDuration: 0.22,
                delay: 0,
                options: [.beginFromCurrentState, .curveEaseInOut],
                animations: animations
            )
        } else {
            UIView.performWithoutAnimation {
                animations()
            }
        }

        reportHostSizeIfChanged()
    }

    // MARK: - Internals: Safe-Area Clamping

    /// Whether the transform only translates (no scale or rotation),
    /// as drag and `move` produce. Presentation and swipe transforms
    /// also scale and are left untouched.
    private func isTranslationOnly(_ t: CGAffineTransform) -> Bool {
        t.a == 1 && t.b == 0 && t.c == 0 && t.d == 1
    }

    /// Returns `transform` adjusted so the whole banner stays inside the
    /// container's safe area.
    ///
    /// The position Auto Layout assigns (identity transform) is always
    /// allowed, so a banner laid out outside the safe area
    /// (`respectsSafeArea == false`) never jumps.
    private func clampedToSafeArea(_ transform: CGAffineTransform, hostView: UIView) -> CGAffineTransform {
        guard let container = hostView.superview else { return transform }

        // Frame without any transform: `center` and `bounds` ignore it.
        let size = hostView.bounds.size
        let base = CGRect(
            x: hostView.center.x - size.width / 2,
            y: hostView.center.y - size.height / 2,
            width: size.width,
            height: size.height
        )
        let safe = container.bounds.inset(by: container.safeAreaInsets)

        let minX = min(safe.minX, base.minX)
        let maxX = max(safe.maxX - size.width, base.minX)
        let minY = min(safe.minY, base.minY)
        let maxY = max(safe.maxY - size.height, base.minY)

        var t = transform
        t.tx = min(max(base.minX + t.tx, minX), maxX) - base.minX
        t.ty = min(max(base.minY + t.ty, minY), maxY) - base.minY
        return t
    }

    // MARK: - Internals: Host Size Observation

    /// Notifies `hostSizeObserver` when the host view size changed since
    /// the last report. Transforms (drag, `move`) do not affect bounds,
    /// so only real size changes are reported.
    private func reportHostSizeIfChanged() {
        guard let size = hostController?.view.bounds.size,
              size != lastReportedHostSize
        else { return }
        lastReportedHostSize = size
        hostSizeObserver?.hostSizeDidChange()
    }

    // MARK: - Internals: Auto-dismiss Scheduling

    /// Schedules the auto-dismiss task for the active banner.
    ///
    /// Auto-dismiss is token-safe: if another banner becomes active
    /// before the delay expires, the dismissal is ignored.
    private func scheduleAutoDismiss() {
        dismissTimer?.cancel()

        dismissTimer = nil
        let seconds = autoDismissAfter
        guard seconds.isFinite, seconds > 0 else { return }
        dismiss(after: seconds)
    }

    // MARK: - Gesture Recognition & Interaction Policy

    /// Controls whether multiple gesture recognizers may recognize simultaneously.
    ///
    /// LucidBanner explicitly disables simultaneous recognition to avoid
    /// ambiguous interactions between drag, swipe, and tap gestures.
    ///
    /// This guarantees deterministic gesture resolution.
    public func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        false
    }

    /// Determines whether a gesture recognizer should receive a touch.
    ///
    /// This method enforces the banner interaction policy:
    /// - When touches are not blocked, gestures outside the banner are ignored.
    /// - When touches are blocked, gestures are constrained to the banner bounds.
    /// - Only banner-related gestures are allowed to proceed.
    ///
    /// This method acts as the first line of defense against unintended interaction.
    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard let hostView = hostController?.view else { return true }

        let location = touch.location(in: hostView)
        let isInsideBanner = hostView.bounds.contains(location)

        // Passthrough mode: ignore touches outside the banner.
        if !blocksTouches && !isInsideBanner {
            return false
        }

        // Blocking mode: gestures are restricted to banner bounds.
        if blocksTouches {
            if gestureRecognizer is UITapGestureRecognizer { return isInsideBanner }
            if gestureRecognizer is UIPanGestureRecognizer { return isInsideBanner }
        }

        return true
    }

    /// Determines whether a gesture may begin based on
    /// interaction state, timing, and banner position.
    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {

        // Prevent interaction immediately after presentation animation.
        if CACurrentMediaTime() < interactionUnlockTime {
            return false
        }

        // Drag mode: always allow pan gestures inside the banner.
        if draggable, gestureRecognizer is UIPanGestureRecognizer {
            return true
        }

        // Swipe-to-dismiss: validate direction and intent.
        if let pan = gestureRecognizer as? UIPanGestureRecognizer,
           let view = pan.view {

            let velocityY = pan.velocity(in: view).y

            switch presentedVPosition {
            case .top:
                // Only upward swipes dismiss a top banner.
                return velocityY < 0

            case .bottom:
                // Only downward swipes dismiss a bottom banner.
                return velocityY > 0

            case .center:
                // Center banners require a strong vertical intent.
                let translation = pan.translation(in: view)
                return abs(translation.y) > abs(translation.x)
                    && abs(velocityY) > 150
            }
        }

        return true
    }

    /// Handles pan gestures for dragging or swipe-to-dismiss,
    /// depending on the current interaction configuration.
    @objc private func handlePanGesture(_ g: UIPanGestureRecognizer) {
        guard let view = hostController?.view else { return }

        // Prevent interaction during initial animation.
        if CACurrentMediaTime() < interactionUnlockTime { return }

        // Drag Mode

        if draggable {
            guard let container = view.superview else { return }

            let translation = g.translation(in: container)

            switch g.state {
            case .began:
                // Capture the starting transform.
                dragStartTransform = view.transform

            case .changed:
                // Apply translation relative to the starting transform,
                // keeping the whole banner inside the safe area.
                let transform = dragStartTransform
                    .translatedBy(x: translation.x, y: translation.y)
                view.transform = clampedToSafeArea(transform, hostView: view)
                view.alpha = 1.0

            case .ended, .cancelled, .failed:
                // End drag without snapping or dismissal.
                UIView.animate(
                    withDuration: 0.25,
                    delay: 0,
                    usingSpringWithDamping: 0.85,
                    initialSpringVelocity: 0.5,
                    options: [.curveEaseOut, .beginFromCurrentState]
                ) {
                    view.alpha = 1.0
                }

            default:
                break
            }
            return
        }

        // Swipe-to-Dismiss Mode

        let translation = g.translation(in: view)
        let dy = translation.y

        func applyTransform(for offsetY: CGFloat) {
            switch presentedVPosition {
            case .top:
                view.transform = CGAffineTransform(
                    translationX: 0,
                    y: min(0, offsetY)
                )

            case .bottom:
                view.transform = CGAffineTransform(
                    translationX: 0,
                    y: max(0, offsetY)
                )

            case .center:
                let t = max(-80, min(80, offsetY))
                let scale = max(0.9, 1.0 - abs(t) / 800.0)
                view.transform = CGAffineTransform(
                    translationX: 0,
                    y: t
                ).scaledBy(x: scale, y: scale)
            }
        }

        switch g.state {
        case .changed:
            applyTransform(for: dy)
            view.alpha = max(
                0.4,
                1.0 - abs(view.transform.ty) / 120.0
            )

        case .ended, .cancelled:
            let velocityY = g.velocity(in: view).y

            let shouldDismiss: Bool = {
                switch presentedVPosition {
                case .top:
                    return dy < -30 || velocityY < -500

                case .bottom:
                    return dy > 30 || velocityY > 500

                case .center:
                    return abs(dy) > 40 || abs(velocityY) > 600
                }
            }()

            if shouldDismiss {
                dismiss()
            } else {
                UIView.animate(
                    withDuration: 0.25,
                    delay: 0,
                    usingSpringWithDamping: 0.85,
                    initialSpringVelocity: 0.5,
                    options: [.curveEaseOut, .beginFromCurrentState]
                ) {
                    view.alpha = 1
                    view.transform = .identity
                }
            }

        default:
            break
        }
    }

    /// Lazily installs the pan gesture recognizer on the banner host view.
    ///
    /// The gesture recognizer is reused across runtime configuration updates,
    /// allowing drag or swipe behavior to be enabled or disabled dynamically
    /// without reattaching the view.
    private func ensurePanGestureInstalled() {
        guard let hostView = hostController?.view else { return }
        if panGestureRef?.view === hostView { return }

        let pan = UIPanGestureRecognizer(
            target: self,
            action: #selector(handlePanGesture(_:))
        )
        pan.cancelsTouchesInView = false
        pan.delegate = self

        hostView.addGestureRecognizer(pan)
        panGestureRef = pan
    }

    /// Handles tap gestures on the banner.
    ///
    /// The tap is ignored if a dismissal animation is in progress.
    /// Otherwise, the registered callback is invoked with the
    /// active banner token and current stage.
    @objc private func handleBannerTap() {
        guard phase != .dismissing else { return }
        onTap?(activeToken, state.payload.stage)
    }
}
