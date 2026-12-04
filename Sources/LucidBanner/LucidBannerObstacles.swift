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
//    For a tab bar, only the area its visible content covers counts:
//    on iOS 26 a tab bar that minimizes on scroll keeps its full frame
//    and only shrinks its content to a small button.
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

        if let tabBar = view as? UITabBar {
            if let rect = convert(coveredRect(of: tabBar), in: tabBar, to: target) { result.append(rect) }
            return
        }
        if view is UIToolbar || view is UINavigationBar {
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

    /// The part of `tabBar` its visible content covers, in its own bounds.
    ///
    /// On iOS 26, `tabBarMinimizeBehavior` collapses the bar to a small
    /// button while the user scrolls, but the `UITabBar` itself keeps its
    /// full frame: only its direct subviews are hidden or shown. Their union
    /// is the area really covered. Older tab bars fill their bounds with a
    /// background view, so the result there is the whole bar.
    static func coveredRect(of tabBar: UITabBar) -> CGRect {
        let covered = tabBar.subviews
            .filter { !$0.isHidden && $0.alpha > 0.01 && !$0.frame.isEmpty }
            .reduce(CGRect.null) { $0.union($1.frame) }
            .intersection(tabBar.bounds)
        return covered.isNull || covered.isEmpty ? tabBar.bounds : covered
    }

    /// Converts through screen space, so views living in another window
    /// of the same scene map correctly onto the banner window.
    private static func convert(_ view: UIView, to target: UIWindow) -> CGRect? {
        convert(view.bounds, in: view, to: target)
    }

    /// Converts `rect`, expressed in `view`'s bounds, onto `target`.
    private static func convert(_ rect: CGRect, in view: UIView, to target: UIWindow) -> CGRect? {
        guard let screen = view.window?.windowScene?.screen else { return nil }
        let space = screen.coordinateSpace
        let onScreen = view.convert(rect, to: space)
        let converted = target.convert(onScreen, from: space)
        guard !converted.isNull, !converted.isEmpty,
              converted.intersects(target.bounds)
        else { return nil }
        return converted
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
