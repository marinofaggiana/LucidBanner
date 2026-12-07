//
//  BannerDemoModel+LaunchScenario.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  Runs a scenario automatically at launch, selected with the
//  `-demoScenario <name>` launch argument. Used to take reproducible
//  README screenshots, e.g.:
//
//      xcrun simctl launch booted com.marinofaggiana.LucidBannerDemo -demoScenario upload
//
//  Launch arguments of the form `-key value` are exposed by UserDefaults.
//

import Foundation

extension BannerDemoModel {

    /// Scenario names accepted by `-demoScenario`.
    enum LaunchScenario: String {
        case upload
        case success
        case error
        case minimized
        case hud
        case blocking
        case bottom
        case placement
        case tabbar
        case tour
        case drag
    }

    func runLaunchScenario() {
        guard let name = UserDefaults.standard.string(forKey: "demoScenario") else { return }
        guard let scenario = LaunchScenario(rawValue: name) else {
            record("Unknown -demoScenario \(name)")
            return
        }

        // Let the first frame settle before presenting.
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            self?.run(scenario)
        }
    }

    private func run(_ scenario: LaunchScenario) {
        switch scenario {
        case .upload:
            simulateUpload(minimizable: false)
        case .success:
            showStage(.success)
        case .error:
            showStage(.error)
        case .hud:
            showHUD()
        case .blocking:
            showBlocking()
        case .bottom:
            showLayout(.centered)
        case .minimized:
            simulateUpload(minimizable: true)
            minimizeActive(after: .seconds(1.5))
        case .placement:
            // Opens the Automatic placement screen, then minimizes an upload
            // next to its floating + button.
            showsPlacementDemo = true
            Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(800))
                self?.simulateUpload(minimizable: true)
                self?.minimizeActive(after: .seconds(1.5))
            }
        case .tabbar:
            // Opens the Minimizing tab bar screen, then minimizes a long upload
            // above its tab bar.
            showsTabBarDemo = true
            Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(800))
                self?.simulateUpload(minimizable: true, steps: 200)
                self?.minimizeActive(after: .seconds(1.5))
            }
        case .tour:
            runTour()
        case .drag:
            // A draggable upload: drag it out of the way by hand to record the
            // README GIF, while the upload keeps running.
            simulateUpload(
                minimizable: false,
                steps: 200,
                draggable: true,
                horizontalLayout: .centered(width: 220),
                cancellable: false
            )
        }
    }

    /// A ~20 s sequence of different banners, for the README GIF:
    /// upload → success, blocking HUD → saved, error, centered layout at the
    /// bottom, then a minimized upload placed next to the + button.
    private func runTour() {
        Task { [weak self] in
            // Upload with progress, then the success stage (auto-dismiss 2 s).
            self?.simulateUpload(minimizable: false, steps: 16)
            try? await Task.sleep(for: .seconds(5))

            // Blocking HUD that turns into "Saved" (auto-dismiss 1.2 s).
            self?.showHUD()
            try? await Task.sleep(for: .seconds(3.8))

            // Error stage, closed after 2 s.
            let error = self?.showStage(.error)
            try? await Task.sleep(for: .seconds(2.0))
            self?.dismiss(token: error, reason: "Tour")
            try? await Task.sleep(for: .seconds(0.3))

            // Fixed-width banner at the bottom (auto-dismiss 2.5 s).
            self?.showLayout(.centered)
            try? await Task.sleep(for: .seconds(2.9))

            // Automatic placement: minimize an upload next to the + button.
            self?.showsPlacementDemo = true
            try? await Task.sleep(for: .seconds(0.9))
            self?.simulateUpload(minimizable: true)
            self?.minimizeActive(after: .seconds(1.5))
        }
    }
}
