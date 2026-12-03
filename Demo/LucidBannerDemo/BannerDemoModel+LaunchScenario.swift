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
        }
    }
}
