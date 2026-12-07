# Changelog

All notable changes to LucidBanner are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/). Until 1.0, minor versions may
contain source-breaking changes; they are always listed under **Changed**.

## [Unreleased]

## [0.9.4] - 2026-12-07

### Fixed
- A banner moved by dragging or by `move(toX:y:)` now always stays fully
  inside the safe area. Dragging is limited on both axes (it was limited
  only vertically), and after a size or safe-area change, such as a
  rotation, the banner is moved back inside instead of being left
  partly or fully off-screen. A banner whose layout position is already
  outside the safe area (`respectsSafeArea: false`) is not moved.

### Added
- SwiftLint configuration, with the same rules as NextcloudKit, and a
  SwiftLint job in CI.

### Demo and docs
- `-demoScenario drag` starts a long draggable upload, used to record the
  README drag GIF.
- The README has a *Dragging and moving* section and a drag GIF, explains
  what LucidBanner is for and when another library may fit better, links
  to Discussions, and shows the Swift Package Index badges.

## [0.9.3] - 2026-12-04

### Fixed
- An automatically placed pill now follows a tab bar that minimizes on
  scroll (iOS 26 `tabBarMinimizeBehavior`). A tab bar is measured by the
  area its visible content covers, since the `UITabBar` keeps its full
  frame when it collapses, and the obstacles are checked while the pill is
  visible, so it moves down next to the collapsed bar and back up when the
  bar expands, instead of floating over content or covering the bar.

### Added
- GitHub Actions CI: unit tests on an iOS simulator and a build of the demo app.
- `.spi.yml` for documentation on the Swift Package Index.
- This changelog.

### Demo
- A *Minimizing tab bar* screen and `-demoScenario tabbar`.

## [0.9.2] - 2026-12-03

### Fixed
- A banner no longer jitters on every content update. Measuring the content
  briefly resized the banner and then animated it back, even when its height
  did not change, so a minimized pill moved up and down during an upload.
- A repositioned banner (for example, a minimized pill) no longer overshoots
  its spot and bounces back: `move(toX:y:)` and `resetPosition()` use a
  critically damped animation.

### Demo
- New `-demoScenario tour`, and a GIF of it at the top of the README.

## [0.9.1] - 2026-12-03

### Added
- Automatic placement for the alternate (minimized) variant:
  `VariantResolution(placement: .automatic)` instead of a fixed `targetPoint`.
  The pill avoids tab bars, toolbars and navigation bars, slides above or
  below them, and keeps its position while it stays free.
- `lucidBannerAvoids` (UIKit) and `.lucidBannerObstacle()` (SwiftUI) to mark
  floating buttons and toolbars as obstacles.
- `compactPayloadUpdate` and `LucidBannerState.isCompact`: when no spot is
  free, the pill switches to a compact payload, and back when it fits again.
- The banner is re-placed automatically when its size changes.
- `LucidBannerPlacement`, a pure geometry solver usable from a custom resolver.

### Demo
- An *Automatic placement* screen with a floating + button marked as an
  obstacle, and `-demoScenario placement`.

## [0.9.0] - 2026-12-02

### Added
- Token-scoped dismissal: `dismiss(for:)`, `dismissAsync(for:)`,
  `dismiss(after:for:)` and `dismissAsync(after:for:)`. A queued token is
  removed from the queue; a stale token is a no-op.
- VoiceOver: banner texts and buttons are exposed to VoiceOver, banners are
  announced when they appear and when their stage changes, and blocking
  banners take VoiceOver focus.
- Unit tests (Swift Testing) for the queue, the lifecycle phases, payload
  merging and stages.
- A new demo app with a feature catalog, a playground, a UIKit integration
  screen, a test bench and `-demoScenario` launch arguments.

### Changed
- `show(policy: .drop)` returns the new, never-alive token instead of the
  active banner's token. **Source-breaking** for code that relied on it.
- `ShowPolicy` and `Stage` are `Sendable`.

### Fixed
- The banner window no longer becomes the key window, so `keyWindow` lookups,
  the first responder and the keyboard of the app are unaffected.
- The banner lifecycle follows its own scene: backgrounding one iPad window no
  longer resets the others, and banners show in visible but unfocused scenes.

## [0.8.0] - 2026-10-06

### Changed
- New logo.

### Fixed
- Banner lifecycle, delayed dismissal and layout updates
  ([#8](https://github.com/marinofaggiana/LucidBanner/pull/8)).

## [0.7.1] - 2026-03-30

### Fixed
- Bug fixes.

## [0.7.0] - 2026-03-12

### Added
- Multi-scene support: `LucidBannerRegistry` keeps one banner per
  `UIWindowScene`.
- `PresentationStyle` for the show and dismiss transitions.

## [0.6.0] - 2026-02-19

### Fixed
- Bug fixes and cleanup.

## [0.5.0] - 2026-02-04

First tagged release.

[Unreleased]: https://github.com/marinofaggiana/LucidBanner/compare/0.9.4...HEAD
[0.9.4]: https://github.com/marinofaggiana/LucidBanner/compare/0.9.3...0.9.4
[0.9.3]: https://github.com/marinofaggiana/LucidBanner/compare/0.9.2...0.9.3
[0.9.2]: https://github.com/marinofaggiana/LucidBanner/compare/0.9.1...0.9.2
[0.9.1]: https://github.com/marinofaggiana/LucidBanner/compare/0.9.0...0.9.1
[0.9.0]: https://github.com/marinofaggiana/LucidBanner/compare/0.8.0...0.9.0
[0.8.0]: https://github.com/marinofaggiana/LucidBanner/compare/0.7.1...0.8.0
[0.7.1]: https://github.com/marinofaggiana/LucidBanner/compare/0.7.0...0.7.1
[0.7.0]: https://github.com/marinofaggiana/LucidBanner/compare/0.6.0...0.7.0
[0.6.0]: https://github.com/marinofaggiana/LucidBanner/compare/0.5.0...0.6.0
[0.5.0]: https://github.com/marinofaggiana/LucidBanner/releases/tag/0.5.0
