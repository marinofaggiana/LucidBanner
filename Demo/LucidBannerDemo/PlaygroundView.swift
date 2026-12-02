//
//  PlaygroundView.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  Every LucidBannerPayload field as a control. "Show" presents a new banner
//  with the selected policy; "Update" applies the same values to the last
//  banner as a partial `LucidBannerPayload.Update`, live.
//

import SwiftUI
import LucidBanner

struct PlaygroundView: View {
    @EnvironmentObject private var model: BannerDemoModel

    // Content
    @State private var title = "Playground banner"
    @State private var subtitle = "Change any setting, then Show or Update"
    @State private var footnote = ""
    @State private var symbol = "sparkles"
    @State private var animation: LucidBanner.LucidBannerAnimationStyle = .none
    @State private var showsProgress = false
    @State private var progress = 0.5
    @State private var stage: StageOption = .none

    // Layout
    @State private var position: LucidBanner.VerticalPosition = .top
    @State private var presentationStyle: LucidBanner.PresentationStyle = .automatic
    @State private var layout: LayoutOption = .stretch
    @State private var width = 320.0
    @State private var margin = 12.0
    @State private var verticalMargin = 8.0
    @State private var respectsSafeArea = true

    // Interaction
    @State private var autoDismissAfter = 0.0
    @State private var swipeToDismiss = true
    @State private var blocksTouches = false
    @State private var draggable = false
    @State private var showsButton = true
    @State private var minimizable = false

    // Presentation
    @State private var policy: LucidBanner.ShowPolicy = .enqueue

    var body: some View {
        Form {
            actionsSection
            contentSection
            layoutSection
            interactionSection
        }
        .navigationTitle("Playground")
    }

    // MARK: - Sections

    private var actionsSection: some View {
        Section {
            Picker("Policy", selection: $policy) {
                ForEach(DemoOptions.policies, id: \.name) { item in
                    Text(item.name).tag(item.policy)
                }
            }
            .pickerStyle(.segmented)

            Button("Show new banner", systemImage: "plus.rectangle.on.rectangle") {
                model.show(
                    makePayload(),
                    policy: policy,
                    name: "Playground",
                    minimizable: minimizable,
                    buttonTitle: showsButton ? "Close" : nil,
                    onButtonTap: { [weak model] token in
                        model?.dismiss(token: token, reason: "Close button")
                    }
                )
            }
            Button("Update last banner", systemImage: "arrow.triangle.2.circlepath") {
                model.update(makeUpdate(), token: model.lastToken)
                model.record("update(for: \(model.lastToken.map(String.init) ?? "nil"))")
            }
            .disabled(model.lastToken == nil)
            Button("Dismiss last banner", systemImage: "xmark.rectangle") {
                model.dismiss(token: model.lastToken, reason: "Playground")
            }
            .disabled(model.lastToken == nil)
            Button("Dismiss all", systemImage: "trash", role: .destructive) {
                model.dismissAll()
            }
        } footer: {
            Text("Update applies these values to the last banner while it is visible. Stage cannot be cleared by an update.")
        }
    }

    private var contentSection: some View {
        Section("Content") {
            TextField("Title", text: $title)
            TextField("Subtitle", text: $subtitle)
            TextField("Footnote", text: $footnote)

            Picker("Symbol", selection: $symbol) {
                ForEach(DemoOptions.symbols, id: \.self) { name in
                    Label(name, systemImage: name).tag(name)
                }
            }
            Picker("Icon animation", selection: $animation) {
                ForEach(DemoOptions.animations, id: \.name) { item in
                    Text(item.name).tag(item.style)
                }
            }
            Picker("Stage", selection: $stage) {
                ForEach(StageOption.allCases) { option in
                    Text(option.title).tag(option)
                }
            }

            Toggle("Progress", isOn: $showsProgress)
            if showsProgress {
                LabeledSlider(title: "Value", value: $progress, range: 0...1, format: { "\(Int($0 * 100))%" })
            }
        }
    }

    private var layoutSection: some View {
        Section("Layout") {
            Picker("Vertical position", selection: $position) {
                ForEach(DemoOptions.positions, id: \.name) { item in
                    Text(item.name).tag(item.position)
                }
            }
            .pickerStyle(.segmented)

            LabeledSlider(title: "Vertical margin", value: $verticalMargin, range: 0...80, format: { "\(Int($0)) pt" })

            Picker("Horizontal layout", selection: $layout) {
                ForEach(LayoutOption.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            if layout.usesWidth {
                LabeledSlider(title: "Width", value: $width, range: 120...600, format: { "\(Int($0)) pt" })
            }
            if layout != .centered {
                LabeledSlider(title: layout == .stretch ? "Margins" : "Offset", value: $margin, range: 0...60, format: { "\(Int($0)) pt" })
            }

            Picker("Presentation style", selection: $presentationStyle) {
                ForEach(DemoOptions.presentationStyles, id: \.name) { item in
                    Text(item.name).tag(item.style)
                }
            }
            Toggle("Respects safe area", isOn: $respectsSafeArea)
        }
    }

    private var interactionSection: some View {
        Section {
            LabeledSlider(title: "Auto-dismiss", value: $autoDismissAfter, range: 0...10, step: 0.5, format: { $0 == 0 ? "Off" : String(format: "%.1f s", $0) })
            Toggle("Swipe to dismiss", isOn: $swipeToDismiss)
            Toggle("Draggable", isOn: $draggable)
            Toggle("Blocks touches", isOn: $blocksTouches)
            Toggle("Close button", isOn: $showsButton)
            Toggle("Minimize on tap", isOn: $minimizable)
        } header: {
            Text("Interaction")
        } footer: {
            Text("Blocks touches disables swipe and drag. Minimize on tap applies to new banners only.")
        }
    }

    // MARK: - Payload

    private var horizontalLayout: LucidBanner.HorizontalLayout {
        layout.layout(width: width, margin: margin)
    }

    private func makePayload() -> LucidBannerPayload {
        LucidBannerPayload(
            title: title,
            subtitle: subtitle,
            footnote: footnote,
            systemImage: symbol,
            imageAnimation: animation,
            progress: showsProgress ? progress : nil,
            stage: stage.stage,
            imageColor: stage.color,
            presentationStyle: presentationStyle,
            vPosition: position,
            verticalMargin: verticalMargin,
            horizontalLayout: horizontalLayout,
            respectsSafeArea: respectsSafeArea,
            autoDismissAfter: autoDismissAfter,
            swipeToDismiss: swipeToDismiss,
            blocksTouches: blocksTouches,
            draggable: draggable
        )
    }

    /// Same values as `makePayload()`, as a patch. Empty texts clear the field,
    /// a disabled progress is cleared with `.nan`.
    private func makeUpdate() -> LucidBannerPayload.Update {
        LucidBannerPayload.Update(
            title: title,
            subtitle: subtitle,
            footnote: footnote,
            systemImage: symbol,
            imageAnimation: animation,
            progress: showsProgress ? progress : .nan,
            stage: stage.stage,
            imageColor: stage.color,
            presentationStyle: presentationStyle,
            vPosition: position,
            verticalMargin: verticalMargin,
            horizontalLayout: horizontalLayout,
            respectsSafeArea: respectsSafeArea,
            autoDismissAfter: autoDismissAfter,
            swipeToDismiss: swipeToDismiss,
            blocksTouches: blocksTouches,
            draggable: draggable
        )
    }
}

#Preview {
    NavigationStack {
        PlaygroundView()
    }
    .environmentObject(BannerDemoModel())
}
