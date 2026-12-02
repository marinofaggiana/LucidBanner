//
//  LucidBannerDemoApp.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  Demo app for LucidBanner. It links the library as a local Swift package
//  (the repository root), so it always builds against the current sources.
//
//  The `WindowGroup` has an id so the test bench can open more windows
//  on iPad, where each window (scene) owns its own LucidBanner instance.
//

import SwiftUI

@main
struct LucidBannerDemoApp: App {
    var body: some Scene {
        WindowGroup(id: "main") {
            RootView()
        }
    }
}
