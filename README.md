[![CI](https://github.com/marinofaggiana/LucidBanner/actions/workflows/ci.yml/badge.svg)](https://github.com/marinofaggiana/LucidBanner/actions/workflows/ci.yml)
[![Swift versions](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fmarinofaggiana%2FLucidBanner%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/marinofaggiana/LucidBanner)
[![Platform](https://img.shields.io/badge/platform-iOS_17+-lightgrey.svg)](https://swiftpackageindex.com/marinofaggiana/LucidBanner)
![License](https://img.shields.io/badge/license-MIT-green.svg)

<div align="center">
    <img src="LucidBanner.png" alt="Logo of LucidBanner" width="256" height="256" />
</div>

# LucidBanner

**Banners, toasts and progress HUDs for SwiftUI apps on iOS.** You write the banner as an ordinary SwiftUI view; LucidBanner shows it above your whole interface, queues it, updates it live, lets the user drag it out of the way and dismisses it.

Used in production by the [Nextcloud iOS app](https://apps.apple.com/app/nextcloud/id1125420102), where it reports upload progress and shows saving HUDs.

Under the hood, each `UIWindowScene` gets a dedicated `UIWindow` above the app interface, and presentation lifecycle, queueing, gestures, layout and updates stay outside your SwiftUI view.

Author: **Marino Faggiana** • License: **MIT**

> **Stabilizing toward 1.0** — The 0.9 releases may still contain source-breaking API changes before 1.0; they are listed in the release notes.

## Screenshots

<table>
  <tr>
    <td align="center" valign="top" width="50%"><img src="Docs/screenshots/tour.gif" alt="A tour of LucidBanner: an upload banner with progress that turns into a success message, a blocking Saving HUD that turns into Saved, an error banner, a fixed-width banner at the bottom, and an upload minimized to a pill that places itself clear of a floating + button" width="300" /><br /><sub>Progress and success, a blocking HUD, an error, a centered layout, and <a href="#automatic-placement">automatic placement</a> of the minimized pill.</sub></td>
    <td align="center" valign="top" width="50%"><img src="Docs/screenshots/drag.gif" alt="An upload banner at the top covers the screen title; it is dragged down and to the left and right edges to show the content underneath, then back up, while its progress keeps going" width="300" /><br /><sub>Drag a <a href="#dragging-and-moving">draggable banner</a> out of the way: the upload keeps going.</sub></td>
  </tr>
</table>

<table>
  <tr>
    <td align="center"><img src="Docs/screenshots/upload-light.png" alt="Top banner with upload progress and a Cancel button" width="220" /><br /><sub>Progress with live updates</sub></td>
    <td align="center"><img src="Docs/screenshots/minimized-light.png" alt="Upload banner minimized to a compact pill at the bottom" width="220" /><br /><sub>Minimized variant</sub></td>
    <td align="center"><img src="Docs/screenshots/hud-light.png" alt="Centered indeterminate HUD saying Saving" width="220" /><br /><sub>Indeterminate HUD</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="Docs/screenshots/error-dark.png" alt="Red error banner at the top in dark mode" width="220" /><br /><sub>Error stage</sub></td>
    <td align="center"><img src="Docs/screenshots/blocking-dark.png" alt="Centered blocking banner with a Done button in dark mode" width="220" /><br /><sub>Blocking banner</sub></td>
    <td align="center"><img src="Docs/screenshots/bottom-dark.png" alt="Fixed-width banner centered at the bottom in dark mode" width="220" /><br /><sub>Centered layout at the bottom</sub></td>
  </tr>
</table>

The screenshots come from the [demo app](#demo-app). Each one can be reproduced by launching the demo with `-demoScenario` (`upload`, `minimized`, `hud`, `success`, `error`, `blocking`, `bottom`, `placement`, `tabbar`, `tour`, `drag`), for example:

```bash
xcrun simctl launch booted com.marinofaggiana.LucidBannerDemo -demoScenario upload
```

`drag` starts a long draggable upload: the drag GIF is recorded by dragging it by hand while the upload runs.

## Why LucidBanner

Most toast libraries attach the toast to the view that presents it. That works until a banner has to outlive that view: an upload that keeps reporting progress while the user navigates, a message from background work that has no view to attach to, or two iPad windows that should not share one banner. LucidBanner is built for those cases:

- **It lives above your app, not inside a view.** Each scene gets its own window, engine and queue, so a banner stays on screen across navigation and sheets, and iPad windows stay independent.
- **One banner can tell the whole story.** Keep the token returned by `show` and move the same banner from progress to success or error, without dismissing it and showing a new one.
- **It is predictable when several things happen at once.** Every request says whether to `.enqueue`, `.replace` the current banner, or `.drop`.
- **It stays out of the way.** A minimized banner can place itself clear of tab bars, toolbars and floating buttons, including tab bars that minimize on scroll.
- **The user can move it out of the way.** A long-running banner, such as a transfer, can be dragged to see the content underneath while it keeps updating, and it always stays fully visible inside the safe area, also after a rotation.
- **It is built for Swift 6.** A main-actor API under strict concurrency, and VoiceOver announcements that do not fire on every progress update.

**When another library may fit better.** LucidBanner has no built-in banner styles: you provide the SwiftUI view. If you want a ready-made look in one line of code, [AlertToast](https://github.com/elai950/AlertToast) (a SwiftUI modifier) or [Drops](https://github.com/omaralbeik/Drops) (Apple-style drops) is quicker to adopt. If you support iOS versions before 17 or want a large catalog of built-in layouts, [SwiftMessages](https://github.com/SwiftKickMobile/SwiftMessages) is a mature choice.

## Highlights

- **Scene-aware:** each `UIWindowScene` has an independent banner engine, queue, and token space.
- **Deterministic queueing:** choose `.enqueue`, `.replace`, or `.drop` for each presentation request.
- **Payload-driven configuration:** content, colors, layout, interactions, progress, stage, and timing are described by `LucidBannerPayload`.
- **Passive SwiftUI rendering:** the supplied SwiftUI view renders `LucidBannerState`; lifecycle logic stays in `LucidBanner`.
- **Incremental live updates:** apply `LucidBannerPayload.Update` patches to the active banner.
- **Flexible placement:** top, center, or bottom placement; stretch, centered, leading, and trailing horizontal layouts.
- **Interaction controls:** optional swipe-to-dismiss, draggable banners that always stay fully on screen, touch blocking, and tap callbacks.
- **Presentation styles:** automatic, slide, scale, and fade transitions.
- **Variant support:** `LucidBannerVariantCoordinator` toggles a banner between standard and alternate variants, applies a resolver-provided payload update, and repositions the active host view, either at a fixed point or automatically, away from tab bars, toolbars and floating buttons.

## Requirements

- iOS 17.0+
- Swift 6.0+
- SwiftUI and UIKit

## Installation

LucidBanner includes a Swift Package manifest.

### Swift Package Manager

In Xcode, choose **File → Add Package Dependencies…**, enter the repository URL, select the desired version or branch, then add **LucidBanner** to the target.

For example, you can declare a tagged version from another package:

```swift
dependencies: [
    .package(url: "https://github.com/marinofaggiana/LucidBanner.git", from: "0.9.3")
]
```

The library product is named `LucidBanner`. This README describes the current source tree; when using a release tag, consult the README at that tag for its API and behavior.

## Demo app

`Demo/LucidBannerDemo.xcodeproj` is an iOS 17+ app that links this package locally, so it always runs against the current sources. Open it, select the **LucidBannerDemo** scheme and run it on a simulator or device. To sign for a device, set your own team in the target's *Signing & Capabilities*.

It contains:

- **Catalog**: one row per feature — positions, stages, icon animations, `.enqueue` / `.replace` / `.drop`, horizontal layouts, presentation styles, safe area, swipe, drag, touch blocking, tap callbacks, progress, the minimizable variant and an indeterminate HUD.
- **Playground**: every payload field as a control; show a new banner with any policy, or update the last one live.
- **Test bench**: manual checks that need a real window scene — key window and keyboard, token-scoped dismissal, multiple windows on iPad, and VoiceOver. Results are written to the event log.
- **Automatic placement**: a file list with a floating + button marked with `.lucidBannerObstacle()`; the minimized pill keeps away from it, and *Force compact* shows the icon-only fallback.
- **Minimizing tab bar** (iOS 26): a `TabView` with `tabBarMinimizeBehavior(.onScrollDown)`; the minimized pill follows the tab bar as it collapses and expands.
- **UIKit integration**: the same library used from a `UIViewController`, with a floating + button marked as an obstacle to try automatic placement.
- **Event log**: tokens, `onTap` callbacks and check results.

## Quick start

Obtain the banner associated with your interface’s `UIWindowScene` from `LucidBannerRegistry`. The registry creates one `LucidBanner` instance per scene and keeps its queue isolated from other windows. Banner, registry, state, and variant coordinator APIs run on the main actor.

The example below selects the first foreground scene for a single-window app. In a multi-window app, pass the scene belonging to the view or view controller that triggered the request.

```swift
import SwiftUI
import UIKit
import LucidBanner

@MainActor
struct ContentView: View {
    @State private var token: Int?

    private var activeScene: UIWindowScene? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
    }

    var body: some View {
        VStack(spacing: 16) {
            Button("Show banner") {
                guard let activeScene else { return }

                let banner = LucidBannerRegistry.shared.banner(for: activeScene)

                let payload = LucidBannerPayload(
                    title: "Upload started",
                    subtitle: "Keep the app active for best performance",
                    systemImage: "arrow.up.circle.fill",
                    imageAnimation: .pulse,
                    stage: .info,
                    backgroundColor: .clear,
                    textColor: .primary,
                    imageColor: .blue,
                    presentationStyle: .automatic,
                    vPosition: .top,
                    verticalMargin: 12,
                    horizontalLayout: .stretch(margins: 16),
                    respectsSafeArea: true,
                    autoDismissAfter: 3,
                    swipeToDismiss: true
                )

                token = banner.show(payload: payload, policy: .enqueue) { state in
                    UploadBannerView(state: state)
                }
            }

            Button("Update progress") {
                guard let activeScene, let token else { return }

                let banner = LucidBannerRegistry.shared.banner(for: activeScene)
                banner.update(
                    payload: .init(
                        subtitle: "Uploading…",
                        progress: 0.66,
                        stage: .info
                    ),
                    for: token
                )
            }

            Button("Dismiss") {
                guard let activeScene else { return }
                LucidBannerRegistry.shared.banner(for: activeScene).dismiss()
            }
        }
        .padding()
    }
}
```

### A SwiftUI banner view

The content closure receives the shared `LucidBannerState`. Read `state.payload` to render the active configuration. Keep presentation and dismissal lifecycle in `LucidBanner`; content-level interactions may deliberately call an external coordinator or callback, such as `LucidBannerVariantCoordinator.handleTap(_:)`.

`LucidBannerState` also publishes `variant`, which is `.standard` or `.alternate`. The variant coordinator changes it while preserving the same state object and token.

```swift
@MainActor
struct UploadBannerView: View {
    @ObservedObject var state: LucidBannerState

    var body: some View {
        HStack(spacing: 12) {
            if let systemImage = state.payload.systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(state.payload.imageColor)
            }

            VStack(alignment: .leading, spacing: 3) {
                if let title = state.payload.title {
                    Text(title)
                        .font(.headline)
                }

                if let subtitle = state.payload.subtitle {
                    Text(subtitle)
                        .font(.subheadline)
                }

                if let footnote = state.payload.footnote {
                    Text(footnote)
                        .font(.footnote)
                }

                if let progress = state.payload.progress {
                    ProgressView(value: progress)
                        .progressViewStyle(.linear)
                }
            }
            .foregroundStyle(state.payload.textColor)

            Spacer(minLength: 0)
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .fill(state.payload.backgroundColor.opacity(0.18))
        }
        .shadow(radius: 12, y: 4)
    }
}
```

## Presentation policies

Use the policy parameter of `show(payload:policy:onTap:content:)` when another banner is visible or transitioning. With no active banner, all three policies present immediately.

Presentation requires a foreground-active scene. Calling `show` for an inactive scene clears queued requests, resets the visible banner without animation, and returns a new token without presenting it.

The optional `onTap` closure passed to `show` receives the active token and the current `LucidBanner.Stage`:

```swift
let token = banner.show(payload: payload, policy: .enqueue, onTap: { token, stage in
    print("Tapped banner \(token ?? -1), stage: \(stage?.rawValue ?? "none")")
}) { state in
    UploadBannerView(state: state)
}
```

| Policy | Behavior |
| --- | --- |
| `.enqueue` | Adds the request to the scene-local FIFO queue. |
| `.replace` | Clears queued requests, dismisses the current banner, then shows the new request. |
| `.drop` | Ignores the request while a banner is active or transitioning. The newly generated token is returned but never becomes alive, so updates and dismissals with it are no-ops and never affect the active banner. |

## Configuring a payload

`LucidBannerPayload` is a complete snapshot. It includes:

```swift
let payload = LucidBannerPayload(
    title: "Download complete",
    subtitle: "report.pdf is available offline",
    footnote: "Tap for details",
    systemImage: "checkmark.circle.fill",
    imageAnimation: .bounce,
    progress: 1,
    stage: .success,
    backgroundColor: .clear,
    textColor: .primary,
    imageColor: .green,
    presentationStyle: .slide,
    vPosition: .bottom,
    verticalMargin: 12,
    horizontalLayout: .centered(width: 320),
    respectsSafeArea: true,
    autoDismissAfter: 4,
    swipeToDismiss: true,
    blocksTouches: false,
    draggable: false
)
```

When `blocksTouches` is `true`, LucidBanner disables both dragging and swipe-to-dismiss for that presentation, even if their payload values are `true`.

### Layout options

```swift
// Full-width, with symmetric margins.
.stretch(margins: 16)

// Floating banner with an explicit width.
.centered(width: 320)

// Fixed-width banner anchored to an edge.
.leading(width: 280, offset: 12)
.trailing(width: 280, offset: 12)
```

Vertical position is `.top`, `.center`, or `.bottom`. Presentation style is `.automatic`, `.slide`, `.scale`, or `.fade`.

### Icon animation styles

`LucidBanner.LucidBannerAnimationStyle` is interpreted by your SwiftUI content; the engine does not apply symbol effects automatically. The simple `UploadBannerView` above renders a static symbol. The available values are `.none`, `.rotate`, `.pulse`, `.pulsebyLayer`, `.drawOn`, `.breathe`, `.bounce`, `.wiggle`, `.scale`, `.scaleUpbyLayer`, and `.variableColor`.

### Semantic stages

`LucidBanner.Stage` is an optional semantic value for application-specific rendering or behavior. The built-in values are `.success`, `.error`, `.info`, `.warning`, `.button`, and `.placeholder`; use `.custom("value")` for your own stage. `rawValue` converts a stage to a string and `init(rawValue:)` restores known values case-insensitively, otherwise creating `.custom`.

## Dragging and moving

With `draggable: true` the user can drag the banner anywhere on screen with one finger, for example to see what an upload banner covers while the upload keeps running. The banner stays where it is released: it does not snap back and is not dismissed. While `draggable` is `true`, the pan gesture moves the banner instead of swiping it away.

The whole banner always stays inside the safe area:

- **While dragging**, it stops at the top, bottom, left and right edges, even if the finger keeps going.
- **After a size or safe-area change**, such as a rotation, Split View, or content that makes the banner taller, a moved banner is pushed back inside instead of being left off-screen.
- **`move(toX:y:for:animated:)`** is limited the same way, so a target point near an edge never places the banner partly outside.

A `.stretch` banner already spans the available width, so it can move sideways only by its margins. A banner laid out outside the safe area (`respectsSafeArea: false`) can always return to that layout position, so it never jumps when the drag starts. `resetPosition(for:animated:)` puts the banner back where the layout placed it.

```swift
// Let the user drag the active banner, then put it back later.
banner.update(payload: LucidBannerPayload.Update(draggable: true), for: token)
banner.resetPosition(for: token, animated: true)
```

## Updating an active banner

Apply a partial patch with `LucidBannerPayload.Update`. Omitted values are unchanged. Progress is clamped to the `0...1` range; pass `Double.nan` to explicitly remove it.

`nil` means “leave unchanged” in an update patch. To clear an existing title, subtitle, or footnote, pass an empty or whitespace-only string; LucidBanner normalizes it to `nil`. `progress` can be cleared with `Double.nan`. The public patch initializer has no explicit clear operation for `systemImage` or `stage`.

```swift
banner.update(
    payload: .init(
        title: "Uploading",
        progress: 0.75,
        stage: .info,
        autoDismissAfter: 0
    ),
    for: token
)

// Explicitly hide a previously displayed progress indicator.
banner.update(payload: .init(progress: .nan), for: token)
```

Updates apply only to the active banner. A token returned for a queued request is not alive until that request is presented; updates for queued or stale tokens are ignored.

Use `isAlive(_:)` before performing delayed or asynchronous updates tied to a token:

```swift
guard banner.isAlive(token) else { return }
banner.update(payload: .init(progress: 0.9), for: token)
```

`Update` can also change `imageAnimation`, colors, `draggable`, `swipeToDismiss`, `blocksTouches`, `presentationStyle`, vertical position and margin, horizontal layout, safe-area behavior, and `autoDismissAfter`. `UpdateValue` is used only for progress: `.unchanged`, `.value(Double)`, or `.clear`.

## Dismissal and queue control

```swift
// Dismiss the banner you presented (recommended).
banner.dismiss(for: token)
await banner.dismissAsync(for: token)

banner.dismiss(after: 2, for: token)
await banner.dismissAsync(after: 2, for: token)

// Dismiss whatever banner is active, whoever presented it.
banner.dismiss()

// Immediately removes the visible banner and clears queued requests.
banner.dismissAll(animated: false)
```

`dismiss(for:)` advances to the next queued request after the current banner finishes dismissing. Pass the token returned by `show(...)`: if it identifies a queued request, only that request is removed from the queue; if it is stale (already dismissed or dropped), nothing happens and the completion runs immediately. Without a token, `dismiss()` dismisses the active banner regardless of who presented it, which can close another caller's banner. `dismissAll(animated:)` clears queued requests, cancels pending timers, and removes the visible banner. Pending dismissal completions are resolved during cleanup.

`dismiss(after:for:completion:)` and auto-dismiss share one timer per banner. Scheduling a new delay replaces the previous timer. Changing `autoDismissAfter` to a different positive value starts a new delay; changing it to `0` cancels the timer. Reapplying the same value does not restart the delay.

A delayed dismissal’s completion runs after dismissal, or when its delay is cancelled or its banner is no longer active. `dismissAsync(after:)` therefore also returns when the delay is cancelled; its return alone does not guarantee that the banner was dismissed.

To discard queued requests, call `dismissAll(animated:)` or present a replacement banner with `.replace`. Do not use `LucidBannerRegistry.remove(for:)` as a queue-reset mechanism while a banner may still be visible: it only removes the registry reference and does not dismiss the existing instance.

## Scene lifecycle

When a scene disconnects, reset its banner before removing the instance from the registry. `remove(for:)` only removes the registry reference:

```swift
func sceneDidDisconnect(_ scene: UIScene) {
    guard let windowScene = scene as? UIWindowScene else { return }
    LucidBannerRegistry.shared.banner(for: windowScene).dismissAll(animated: false)
    LucidBannerRegistry.shared.remove(for: windowScene)
}
```

LucidBanner dismisses the visible banner when its own scene enters the background; other scenes are not affected. Queued requests and pending timers are cleared as part of the reset.

Banners are presented while the scene is in the foreground, active or inactive. This includes a visible but unfocused iPad scene in Split View or Stage Manager. Requests made while the scene is in the background are dropped: the returned token never becomes alive.

The banner window is shown without becoming the key window, so `UIWindowScene.keyWindow`, the first responder and the keyboard of the application's window are unaffected.

## Accessibility

LucidBanner does not wrap your content in a single accessibility element: VoiceOver reads the texts and reaches the buttons of your SwiftUI content directly. Give your views the usual accessibility labels and traits. A VoiceOver double-tap on the content still triggers the `onTap` callback.

When VoiceOver is running:

- A non-blocking banner announces its `title`, `subtitle` and `footnote` when it appears, without moving VoiceOver focus.
- A blocking banner (`blocksTouches: true`) moves VoiceOver focus into the banner, and the rest of the app is hidden from VoiceOver while it is visible.
- On a banner already on screen, a `stage` change (for example from progress to `.success` or `.error`) is announced again, and turning on `blocksTouches` moves focus into the banner. Plain text and progress updates are not announced, so frequent updates do not flood VoiceOver.

Banners whose payload carries no text (fully custom content) are not announced; set at least a `title` in the payload to get an announcement.

## Alternate variants

`LucidBannerVariantCoordinator` manages a standard/alternate visual state for one scene-scoped banner. It does not decide the alternate layout itself: your resolver receives the current window, host view, safe-area insets, state, and token, then returns an optional target point (or an automatic `placement`, see [Automatic placement](#automatic-placement)) and payload update. Returning to the standard variant reapplies the stored payload through `LucidBannerPayload.Update(from:)`. The restoration helper restores absent optional values as well as presentation style.

```swift
let coordinator = LucidBannerVariantCoordinator(banner: banner)
let token = banner.show(payload: payload) { state in
    UploadBannerView(state: state)
        .onTapGesture {
            coordinator.handleTap(state)
        }
}

coordinator.register(token: token, resolveVariant: { context in
    .init(
        targetPoint: CGPoint(
            x: context.bounds.midX,
            y: context.safeAreaInsets.top + 60
        ),
        payloadUpdate: .init(
            title: "Expanded controls",
            horizontalLayout: .centered(width: 300)
        )
    )
})
```

The content above retains the coordinator through its tap handler. Returning to the standard variant restores the captured payload, including values changed while the alternate variant was active.

The banner engine remeasures content when the window bounds or safe area change. Call `notifyLayoutChanged(animated:)` when the alternate target position also needs to be recalculated; the coordinator additionally listens for device orientation changes.

### Automatic placement

Every screen and device is different: a tab bar on one screen, a floating button on another, an iPad in Split View, an iPhone in landscape. Instead of a fixed `targetPoint`, return a `placement` and the coordinator finds a free spot itself:

```swift
coordinator.register(token: token) { _ in
    .init(
        placement: .automatic,
        payloadUpdate: .init(horizontalLayout: .centered(width: 120))
    )
}
```

After applying the payload update, the coordinator measures the banner and tries the anchors in order (bottom center, bottom leading, bottom trailing, then the top ones). An anchor that touches an obstacle slides away from its edge until it is clear (above a tab bar, below a navigation bar). If the slide would exceed a quarter of the usable height (for example, next to a tall side toolbar), the anchor is skipped. The last chosen anchor is kept while it stays free, so the banner does not jump around.

Obstacles come from two sources:

- **System bars, detected automatically:** visible `UITabBar`, `UIToolbar` and `UINavigationBar` in the scene's windows. For a tab bar, only the area its visible content covers counts, so on iOS 26 a tab bar minimized on scroll is measured at its collapsed size.
- **Views you mark:** floating buttons, floating toolbars, mini players.

```swift
// UIKit
fabButton.lucidBannerAvoids = true

// SwiftUI
FloatingActionButton()
    .lucidBannerObstacle()
```

The banner is measured after the payload update, so larger pills are placed by their real size. When the size changes later (longer text, Dynamic Type), the coordinator re-places the banner automatically.

Obstacles are also followed while the pill is visible. Some bars change size on their own: on iOS 26, a tab bar with `tabBarMinimizeBehavior(.onScrollDown)` collapses while the user scrolls and expands again later. The coordinator checks the obstacles every 0.1 s while an automatically placed pill is on screen, and moves it when they change: down next to the collapsed tab bar, back up when it expands. The check stops as soon as the banner returns to its standard variant or is dismissed.

If no spot is free at the regular size, provide a `compactPayloadUpdate`. The coordinator applies it and sets `state.isCompact = true`, so your content can show less (for example, only the icon). As soon as the regular size fits again, it reapplies `payloadUpdate` and clears `isCompact`. The compact update should only change fields that `payloadUpdate` also sets, typically `horizontalLayout`:

```swift
.init(
    placement: .automatic,
    payloadUpdate: .init(horizontalLayout: .centered(width: 120)),
    compactPayloadUpdate: .init(horizontalLayout: .centered(width: 56))
)
```

Normal content such as lists and grids is not an obstacle: a compact banner may cover scrolling content. Customize the behavior with `LucidBannerPlacement(anchors:margin:spacing:maxShiftFraction:fallbackSize:)`, Obstacles that appear, disappear or move are picked up by the periodic check; call `notifyLayoutChanged(animated:)` to re-place the pill right away (for example, just after hiding a tab bar). The placement solver is pure geometry, so you can also call `resolve(bannerSize:safeFrame:obstacles:previous:)` directly from your own resolver.

> **Tip:** for a persistent mini bar that belongs to a SwiftUI `TabView` (for example, a mini player), iOS 26 also offers `tabViewBottomAccessory`: it sits above the tab bar, moves inline when the bar collapses, and `tabViewBottomAccessoryPlacement` tells your view where it is. LucidBanner lives in its own window above the app instead, so it also works from UIKit, outside a `TabView`, and for transient banners such as uploads and errors.

## Runtime controls and inspection

```swift
// The UIWindowScene owned by this banner instance.
let scene = banner.windowScene

// Reposition the active banner in window coordinates.
banner.move(toX: 180, y: 96, for: token, animated: true)
banner.resetPosition(for: token, animated: true)

// Inspect the active banner.
let frame = banner.currentFrameInWindow(for: token)
let hostView = banner.currentHostView(for: token)
let state = banner.currentState(for: token)

// Adjust live interaction and layout behavior.
banner.setDraggingEnabled(false, for: token)
banner.setRespectsSafeArea(true, for: token, animated: true)
banner.requestRelayout(animated: true)
```

`move(toX:y:for:animated:)`, `resetPosition(for:animated:)`, `currentFrameInWindow(for:)`, `currentHostView(for:)`, and `setDraggingEnabled(_:for:)` use the active banner when their token is omitted. `currentState(for:)` returns `nil` for a stale or non-active token.

`setDraggingEnabled(_:for:)` enables or disables the installed pan gesture, which handles both dragging and swipe-to-dismiss. It only overrides the gesture’s enabled state and does not change the payload. Configure dragging and swipe-to-dismiss through `Update`; subsequent payload updates reapply the effective gesture configuration.

`move(toX:y:for:animated:)` keeps the whole banner inside the safe area; see [Dragging and moving](#dragging-and-moving).

`setRespectsSafeArea(_:for:animated:)` updates both the active layout and `state.payload.respectsSafeArea`.

## Utility extensions

```swift
let cleanedTitle = rawTitle.trimmedNilIfEmpty
let onlyIfNonEmpty = rawTitle.nilIfEmpty
```

`trimmedNilIfEmpty` removes leading/trailing whitespace and returns `nil` for an empty result. `nilIfEmpty` only checks direct emptiness.

## Running the tests

The package targets iOS only, so `swift test` on macOS does not work. Run the Swift Testing suites on an iOS simulator:

```bash
xcodebuild test -scheme LucidBanner -destination "platform=iOS Simulator,name=iPhone 17"
```

The tests cover the UI-free logic: token generation and show policies (`LucidBannerQueue`), lifecycle phases (`LucidBannerPhase`), payload normalization and update merging, and stage parsing.

## Questions and feedback

Have a question, an idea, or want to show how you use LucidBanner? Join the [Discussions](https://github.com/marinofaggiana/LucidBanner/discussions). For bugs, please [open an issue](https://github.com/marinofaggiana/LucidBanner/issues).

## License

MIT License. See `LICENSE`.
