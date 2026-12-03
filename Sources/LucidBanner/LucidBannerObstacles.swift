//
//  LucidBannerObstacles.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  Collects the rectangles an automatically placed banner must avoid.
//
//  Two sources:
//  - System bars detected automatically in the scene's app windows:
//    UITabBar, UIToolbar and UINavigationBar (visible ones only).
//  - Views the app marks explicitly: floating buttons, floating
//    toolbars, mini players, anything a heuristic cannot know about.
//
//  Marking is opt-in and cheap:
//  - UIKit:   `fabButton.lucidBannerAvoids = true`
//  - SwiftUI: `.lucidBannerObstacle()`
//
//  Normal content (lists, grids, text) is intentionally NOT an
//  obstacle: a compact banner may cover scrolling content.
//

@preconcurrency import UIKit
import SwiftUI

/// Registry and collector of obstacle rectangles for automatic placement.
@MainActor
public enum LucidBannerObstacles {

    /// Explicitly marked views (weakly held).
    private static let marked = NSHashTable<UIView>.weakObjects()

    /// Whether tab bars, toolbars and navigation bars are detected automatically.
    public static var detectsSystemBars = true

    /// Marks `view` as an obstacle.
    public static func register(_ view: UIView) {
        marked.add(view)
    }

    /// Removes the mark from `view`.
    public static func unregister(_ view: UIView) {
        marked.remove(view)
    }

    /// Whether `view` is explicitly marked.
    public static func isRegistered(_ view: UIView) -> Bool {
        marked.contains(view)
    }

    /// Returns the frames of all visible obstacles in `scene`,
    /// converted to `target`'s coordinate space.
    ///
    /// Banner windows are skipped, so a banner never avoids itself.
    public static func frames(in scene: UIWindowScene, convertedTo target: UIWindow) -> [CGRect] {
        var result: [CGRect] = []

        for view in marked.allObjects where view.window?.windowScene === scene {
            if isEffectivelyVisible(view), let rect = convert(view, to: target) {
                result.append(rect)
            }
        }

        if detectsSystemBars {
            for window in scene.windows where !(window is LucidBannerWindow) {
                guard !window.isHidden, window.alpha > 0.01 else { continue }
                collectSystemBars(in: window, into: &result, target: target)
            }
        }

        return result
    }

    // MARK: - Helpers

    private static func collectSystemBars(in view: UIView, into result: inout [CGRect], target: UIWindow) {
        guard !view.isHidden, view.alpha > 0.01 else { return }

        if view is UITabBar || view is UIToolbar || view is UINavigationBar {
            if let rect = convert(view, to: target) { result.append(rect) }
            return
        }

        // Bars never live inside scrolling content; skipping it keeps the
        // walk cheap even with large collection views.
        if view is UIScrollView { return }

        for subview in view.subviews {
            collectSystemBars(in: subview, into: &result, target: target)
        }
    }

    private static func isEffectivelyVisible(_ view: UIView) -> Bool {
        guard view.window != nil else { return false }
        var current: UIView? = view
        while let v = current {
            if v.isHidden || v.alpha <= 0.01 { return false }
            current = v.superview
        }
        return true
    }

    /// Converts through screen space, so views living in another window
    /// of the same scene map correctly onto the banner window.
    private static func convert(_ view: UIView, to target: UIWindow) -> CGRect? {
        guard let screen = view.window?.windowScene?.screen else { return nil }
        let space = screen.coordinateSpace
        let onScreen = view.convert(view.bounds, to: space)
        let rect = target.convert(onScreen, from: space)
        guard !rect.isNull, !rect.isEmpty,
              rect.intersects(target.bounds)
        else { return nil }
        return rect
    }
}

// MARK: - UIKit

public extension UIView {
    /// When `true`, automatically placed banners keep away from this view.
    @MainActor
    var lucidBannerAvoids: Bool {
        get { LucidBannerObstacles.isRegistered(self) }
        set {
            if newValue {
                LucidBannerObstacles.register(self)
            } else {
                LucidBannerObstacles.unregister(self)
            }
        }
    }
}

// MARK: - SwiftUI

public extension View {
    /// Marks this view as an obstacle for automatically placed banners.
    ///
    /// - Parameter isActive: Pass `false` to remove the mark temporarily.
    func lucidBannerObstacle(_ isActive: Bool = true) -> some View {
        background(LucidBannerObstacleMarker(isActive: isActive))
    }
}

/// Invisible UIKit view that mirrors the SwiftUI view's frame
/// and registers itself as an obstacle.
private struct LucidBannerObstacleMarker: UIViewRepresentable {
    let isActive: Bool

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.lucidBannerAvoids = isActive
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        uiView.lucidBannerAvoids = isActive
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: ()) {
        uiView.lucidBannerAvoids = false
    }
}
