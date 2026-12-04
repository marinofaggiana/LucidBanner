//
//  RootView.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  Root of each window. It owns the per-window `BannerDemoModel`, binds it
//  to the window's scene, and lists the scenario catalog, the tools
//  (playground, test bench, UIKit integration) and the event log.
//

import SwiftUI

struct RootView: View {
    @StateObject private var model = BannerDemoModel()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        PlaygroundView()
                    } label: {
                        Label("Playground", systemImage: "slider.horizontal.3")
                    }
                    NavigationLink {
                        TestBenchView()
                    } label: {
                        Label("Test bench", systemImage: "checklist")
                    }
                    NavigationLink {
                        UIKitDemoView()
                            .navigationTitle("UIKit integration")
                            .navigationBarTitleDisplayMode(.inline)
                    } label: {
                        Label("UIKit integration", systemImage: "square.stack.3d.up")
                    }
                } footer: {
                    Text("Banners appear above everything, including this list. Tokens and callbacks are written to the event log at the bottom.")
                }

                CatalogSections()

                Section {
                    Button("Dismiss all banners", systemImage: "trash", role: .destructive) {
                        model.dismissAll()
                    }
                }

                EventLogSection(limit: 20)
            }
            .navigationTitle("LucidBanner")
            .navigationDestination(isPresented: $model.showsPlacementDemo) {
                PlacementDemoView()
            }
        }
        .background {
            WindowSceneReader { scene in
                model.attach(to: scene)
            }
            .frame(width: 0, height: 0)
        }
        .fullScreenCover(isPresented: $model.showsTabBarDemo) {
            TabBarDemoView()
                .environmentObject(model)
        }
        .environmentObject(model)
    }
}

#Preview {
    RootView()
}
