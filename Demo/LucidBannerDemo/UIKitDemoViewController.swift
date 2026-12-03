//
//  UIKitDemoViewController.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  LucidBanner used from plain UIKit code, without any SwiftUI model:
//  the banner is looked up from the view's window scene, the content is
//  still a SwiftUI view, and progress is driven from the view controller.
//

import UIKit
import SwiftUI
import LucidBanner

final class UIKitDemoViewController: UIViewController {

    /// Kept alive for the minimizable banner.
    private var coordinator: LucidBannerVariantCoordinator?
    private var uploadTask: Task<Void, Never>?

    /// The banner of the scene this view controller is displayed in.
    private var banner: LucidBanner? {
        guard let scene = view.window?.windowScene else { return nil }
        return LucidBannerRegistry.shared.banner(for: scene)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground

        let explanation = UILabel()
        explanation.text = "These buttons call LucidBanner from a UIViewController."
        explanation.font = .preferredFont(forTextStyle: .footnote)
        explanation.textColor = .secondaryLabel
        explanation.numberOfLines = 0
        explanation.textAlignment = .center
        explanation.adjustsFontForContentSizeCategory = true

        let stack = UIStackView(arrangedSubviews: [
            explanation,
            makeButton("Show a banner", systemImage: "bell.fill") { [weak self] in self?.showSimple() },
            makeButton("Minimizable upload", systemImage: "arrow.up.circle.fill") { [weak self] in self?.showUpload() },
            makeButton("Dismiss all", systemImage: "trash") { [weak self] in self?.banner?.dismissAll() }
        ])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: view.readableContentGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.readableContentGuide.trailingAnchor)
        ])

        addFloatingButton()
    }

    /// A floating "+" button in the bottom-trailing corner, like the one in
    /// many file apps. It is marked as an obstacle, so the minimized pill
    /// is placed away from it automatically.
    private func addFloatingButton() {
        var config = UIButton.Configuration.filled()
        config.image = UIImage(systemName: "plus")
        config.cornerStyle = .capsule
        config.buttonSize = .large
        let fab = UIButton(configuration: config)
        fab.translatesAutoresizingMaskIntoConstraints = false
        fab.lucidBannerAvoids = true

        view.addSubview(fab)
        NSLayoutConstraint.activate([
            fab.widthAnchor.constraint(equalToConstant: 56),
            fab.heightAnchor.constraint(equalToConstant: 56),
            fab.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
            fab.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20)
        ])
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        uploadTask?.cancel()
    }

    // MARK: - Actions

    private func showSimple() {
        guard let banner else { return }
        let payload = LucidBannerPayload(
            title: "Hello from UIKit",
            subtitle: "Presented by a UIViewController",
            systemImage: "bell.fill",
            imageAnimation: .wiggle,
            imageColor: .orange,
            vPosition: .bottom,
            verticalMargin: 8,
            horizontalLayout: .stretch(margins: 12),
            autoDismissAfter: 2.5,
            swipeToDismiss: true
        )
        banner.show(payload: payload) { state in
            DemoBannerView(state: state)
        }
    }

    private func showUpload() {
        guard let banner else { return }
        uploadTask?.cancel()

        let coordinator = LucidBannerVariantCoordinator(banner: banner)
        self.coordinator = coordinator

        let payload = LucidBannerPayload(
            title: "Uploading from UIKit…",
            subtitle: "photo.heic — 0%",
            footnote: "Tap to minimize",
            systemImage: "arrow.up.circle.fill",
            imageAnimation: .pulse,
            progress: 0,
            stage: .info,
            imageColor: .blue,
            vPosition: .top,
            verticalMargin: 8,
            horizontalLayout: .stretch(margins: 12)
        )

        var token = 0
        token = banner.show(payload: payload, policy: .replace) { state in
            DemoBannerView(
                state: state,
                coordinator: coordinator,
                buttonTitle: "Cancel",
                onButtonTap: { banner.dismiss(for: token) }
            )
        }

        coordinator.register(token: token) { context in
            // Minimized: a compact pill placed automatically, away from
            // tab bars, toolbars and views marked as obstacles.
            LucidBannerVariantCoordinator.VariantResolution(
                placement: .automatic,
                payloadUpdate: LucidBannerPayload.Update(horizontalLayout: .centered(width: 120)),
                compactPayloadUpdate: LucidBannerPayload.Update(horizontalLayout: .centered(width: 56))
            )
        }

        let uploadToken = token
        uploadTask = Task {
            let token = uploadToken
            for step in 1...60 {
                try? await Task.sleep(for: .milliseconds(150))
                guard !Task.isCancelled, banner.isAlive(token) else { return }
                let progress = Double(step) / 60
                banner.update(
                    payload: .init(subtitle: "photo.heic — \(Int(progress * 100))%", progress: progress),
                    for: token
                )
            }
            guard banner.isAlive(token) else { return }
            banner.update(
                payload: .init(
                    title: "Upload complete",
                    subtitle: "photo.heic",
                    footnote: "",
                    systemImage: "checkmark.circle.fill",
                    imageAnimation: .bounce,
                    progress: .nan,
                    stage: .success,
                    imageColor: .green,
                    autoDismissAfter: 2
                ),
                for: token
            )
        }
    }

    // MARK: - Helpers

    private func makeButton(_ title: String, systemImage: String, action: @escaping @MainActor @Sendable () -> Void) -> UIButton {
        var configuration = UIButton.Configuration.filled()
        configuration.title = title
        configuration.image = UIImage(systemName: systemImage)
        configuration.imagePadding = 8
        return UIButton(configuration: configuration, primaryAction: UIAction { _ in action() })
    }
}
