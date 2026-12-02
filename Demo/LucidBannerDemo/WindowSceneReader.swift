//
//  WindowSceneReader.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  LucidBanner is scene-scoped: every window needs the banner instance
//  of its own `UIWindowScene`. SwiftUI does not expose the scene directly,
//  so this invisible UIKit view reports it once it is attached to a window.
//

import SwiftUI
import UIKit

/// Invisible view that reports the `UIWindowScene` hosting it.
///
/// Place it in a `.background` of the root view of each window.
struct WindowSceneReader: UIViewRepresentable {
    let onResolve: (UIWindowScene) -> Void

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.onResolve = onResolve
        return view
    }

    func updateUIView(_ uiView: ProbeView, context: Context) {
        uiView.onResolve = onResolve
    }

    /// UIKit view notified when it joins a window.
    final class ProbeView: UIView {
        var onResolve: ((UIWindowScene) -> Void)?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            isAccessibilityElement = false
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) is not supported")
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard let scene = window?.windowScene else { return }
            // Defer to the next run loop turn: this may run during a SwiftUI
            // view update, where publishing model changes is not allowed.
            Task { @MainActor [weak self] in
                self?.onResolve?(scene)
            }
        }
    }
}
