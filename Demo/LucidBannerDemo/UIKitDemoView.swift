//
//  UIKitDemoView.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//

import SwiftUI

/// Hosts `UIKitDemoViewController` in the SwiftUI navigation stack.
struct UIKitDemoView: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIKitDemoViewController {
        UIKitDemoViewController()
    }

    func updateUIViewController(_ uiViewController: UIKitDemoViewController, context: Context) {}
}
