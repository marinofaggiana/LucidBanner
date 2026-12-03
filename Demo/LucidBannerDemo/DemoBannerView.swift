//
//  DemoBannerView.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  SwiftUI content used by every banner in the demo.
//
//  It is a pure function of `LucidBannerState`: it renders the payload
//  (icon, texts, progress, stage colors) and the variant, and never
//  presents or dismisses anything by itself. Actions are forwarded:
//  - the optional button calls `onButtonTap`;
//  - a tap toggles the minimized variant through the coordinator, if any.
//

import SwiftUI
import LucidBanner

struct DemoBannerView: View {
    @ObservedObject var state: LucidBannerState

    /// When set, tapping the banner toggles the minimized (alternate) variant.
    var coordinator: LucidBannerVariantCoordinator?

    /// Optional trailing button, e.g. "Cancel" or "Done".
    var buttonTitle: String?
    var onButtonTap: (() -> Void)?

    private var payload: LucidBannerPayload {
        state.payload
    }

    private var isMinimized: Bool {
        state.variant == .alternate
    }

    /// Accent color derived from the semantic stage.
    private var tint: Color {
        switch payload.stage {
        case .success?: .green
        case .error?: .red
        case .warning?: .orange
        case .info?: .blue
        default: .accentColor
        }
    }

    var body: some View {
        if let coordinator {
            card
                .contentShape(Rectangle())
                .onTapGesture { coordinator.handleTap(state) }
                .accessibilityHint(isMinimized ? "Double-tap to expand" : "Double-tap to minimize")
        } else {
            card
        }
    }

    // MARK: - Card

    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: isMinimized ? 18 : 20, style: .continuous)

        return Group {
            if isMinimized {
                minimizedContent
            } else {
                expandedContent
            }
        }
        .padding(.horizontal, isMinimized ? 12 : 16)
        .padding(.vertical, isMinimized ? 8 : 12)
        .frame(maxWidth: .infinity, alignment: isMinimized ? .center : .leading)
        .background {
            shape.fill(.regularMaterial)
            shape.fill(payload.backgroundColor)
        }
        .overlay {
            shape.strokeBorder(tint.opacity(0.35), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
    }

    // MARK: - Variants

    private var expandedContent: some View {
        HStack(alignment: .center, spacing: 12) {
            icon(font: .title2.weight(.semibold))
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 3) {
                if let title = payload.title {
                    Text(title)
                        .font(.headline)
                }
                if let subtitle = payload.subtitle {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if let footnote = payload.footnote {
                    Text(footnote)
                        .font(.footnote)
                        .foregroundStyle(.tertiary)
                }
                if let progress = payload.progress {
                    ProgressView(value: progress)
                        .tint(tint)
                        .padding(.top, 4)
                        .accessibilityLabel("Progress")
                }
            }
            .foregroundStyle(payload.textColor)

            Spacer(minLength: 0)

            if let buttonTitle, let onButtonTap, payload.stage != .success {
                Button(buttonTitle, action: onButtonTap)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(tint)
            }
        }
    }

    private var minimizedContent: some View {
        HStack(spacing: 6) {
            icon(font: .body.weight(.semibold))

            // Compact: no free spot for the full pill, show the icon only.
            if let progress = payload.progress, !state.isCompact {
                Text("\(Int(progress * 100))%")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(payload.textColor)
            }
        }
    }

    @ViewBuilder
    private func icon(font: Font) -> some View {
        if let symbol = payload.systemImage {
            Image(systemName: symbol)
                .font(font)
                .foregroundStyle(payload.imageColor)
                .bannerSymbolEffect(payload.imageAnimation)
                .accessibilityHidden(true)
        }
    }
}

#Preview("Expanded") {
    DemoBannerView(
        state: LucidBannerState(payload: LucidBannerPayload(
            title: "Uploading…",
            subtitle: "report.pdf — 40%",
            footnote: "Tap to minimize",
            systemImage: "arrow.up.circle.fill",
            imageAnimation: .pulse,
            progress: 0.4,
            stage: .info,
            imageColor: .blue
        )),
        buttonTitle: "Cancel",
        onButtonTap: {}
    )
    .padding()
}
