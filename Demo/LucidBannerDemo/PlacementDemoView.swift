//
//  PlacementDemoView.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  A file-list screen with a floating "+" button marked with
//  `.lucidBannerObstacle()`. Tapping "+" starts a minimizable upload and
//  minimizes it, so the pill is placed automatically away from the button
//  and the navigation bar.
//
//  "Force compact" leaves only the bottom-trailing corner and forbids
//  sliding: the pill overlaps "+", finds no free spot and switches to its
//  compact payload (`state.isCompact`), showing only the icon.
//

import SwiftUI
import LucidBanner

struct PlacementDemoView: View {
    @EnvironmentObject private var model: BannerDemoModel

    var body: some View {
        List {
            Section {
                Toggle("Force compact", isOn: $model.forceCompactPlacement)
            } footer: {
                Text("Tap + to start an upload; it minimizes after a moment. Force compact leaves only the corner of the + button, so the pill shrinks to the icon.")
            }

            Section("Files") {
                ForEach(1...30, id: \.self) { index in
                    Label("Document \(index).pdf", systemImage: "doc")
                }
            }
        }
        .overlay(alignment: .bottomTrailing) {
            Button {
                model.simulateUpload(minimizable: true)
                model.minimizeActive(after: .seconds(1.5))
            } label: {
                Image(systemName: "plus")
                    .font(.title2.weight(.semibold))
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.circle)
            .controlSize(.large)
            .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
            .lucidBannerObstacle()
            .padding(20)
            .accessibilityLabel("Start upload")
        }
        .navigationTitle("Automatic placement")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: model.forceCompactPlacement) {
            model.coordinator?.notifyLayoutChanged(animated: true)
        }
    }
}
