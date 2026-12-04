//
//  TabBarDemoView.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  A TabView whose tab bar minimizes while the list scrolls down
//  (`tabBarMinimizeBehavior(.onScrollDown)`, iOS 26 and later).
//  "Upload" starts a minimizable upload and minimizes it: the pill is
//  placed above the tab bar and follows it as it collapses and expands.
//

import SwiftUI
import LucidBanner

struct TabBarDemoView: View {
    @EnvironmentObject private var model: BannerDemoModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        TabView {
            fileList
                .tabItem { Label("Files", systemImage: "folder") }
            fileList
                .tabItem { Label("Photos", systemImage: "photo") }
            fileList
                .tabItem { Label("More", systemImage: "ellipsis") }
        }
        .minimizesTabBarOnScroll()
    }

    private var fileList: some View {
        NavigationStack {
            List {
                Section {
                    Text("Tap Upload, then scroll down: the tab bar collapses and the minimized pill follows it. Scroll up to expand the bar again.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Files") {
                    ForEach(1...60, id: \.self) { index in
                        Label("Document \(index).pdf", systemImage: "doc")
                    }
                }
            }
            .navigationTitle("Minimizing tab bar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") {
                        model.dismissAll()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Upload", systemImage: "arrow.up.circle") {
                        model.simulateUpload(minimizable: true, steps: 200)
                        model.minimizeActive(after: .seconds(1.5))
                    }
                }
            }
        }
    }
}

private extension View {
    /// Collapses the tab bar while scrolling down, where available.
    @ViewBuilder
    func minimizesTabBarOnScroll() -> some View {
        if #available(iOS 26.0, *) {
            tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
    }
}
