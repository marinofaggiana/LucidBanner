//
//  CatalogSections.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//
//  Overview:
//  The scenario catalog: one row per LucidBanner feature, grouped by topic.
//  Each row calls a method of `BannerDemoModel+Scenarios`.
//

import SwiftUI
import LucidBanner

struct CatalogSections: View {
    @EnvironmentObject private var model: BannerDemoModel

    var body: some View {
        Section("Basics") {
            ForEach(DemoOptions.positions, id: \.name) { item in
                ScenarioRow(title: "\(item.name) banner", detail: "vPosition: .\(item.name.lowercased()), auto-dismiss after 3 s", symbol: "rectangle.inset.topleft.filled") {
                    model.showPosition(item.position)
                }
            }
            ForEach([StageOption.info, .success, .warning, .error]) { option in
                ScenarioRow(title: "Stage: \(option.title)", detail: "Semantic stage driving colors and icon", symbol: "flag.fill") {
                    model.showStage(option)
                }
            }
            ScenarioRow(title: "Icon animations", detail: "Cycles through every LucidBannerAnimationStyle", symbol: "sparkles") {
                model.cycleIconAnimations()
            }
        }

        Section("Policies and queue") {
            ScenarioRow(title: "Enqueue three banners", detail: ".enqueue shows them one after the other", symbol: "list.number") {
                model.showQueue()
            }
            ScenarioRow(title: "Replace", detail: ".replace dismisses the active banner and clears the queue", symbol: "arrow.2.squarepath") {
                model.showReplace()
            }
            ScenarioRow(title: "Drop", detail: ".drop ignores the request while a banner is visible", symbol: "hand.raised.fill") {
                model.showDrop()
            }
        }

        Section("Layout and presentation") {
            ForEach(LayoutOption.allCases) { option in
                ScenarioRow(title: "Layout: \(option.title)", detail: "HorizontalLayout.\(option.rawValue)", symbol: "rectangle.split.3x1") {
                    model.showLayout(option)
                }
            }
            ForEach(DemoOptions.presentationStyles, id: \.name) { item in
                ScenarioRow(title: "Presentation: \(item.name)", detail: "PresentationStyle.\(item.name.lowercased())", symbol: "wand.and.stars") {
                    model.showPresentationStyle(item.style)
                }
            }
            ScenarioRow(title: "Ignore the safe area", detail: "respectsSafeArea: false", symbol: "rectangle.bottomthird.inset.filled") {
                model.showIgnoringSafeArea()
            }
        }

        Section("Interaction") {
            ScenarioRow(title: "Swipe to dismiss", detail: "No auto-dismiss: swipe the banner away", symbol: "hand.draw.fill") {
                model.showSwipeToDismiss()
            }
            ScenarioRow(title: "Draggable", detail: "Move the banner freely", symbol: "arrow.up.and.down.and.arrow.left.and.right") {
                model.showDraggable()
            }
            ScenarioRow(title: "Blocking", detail: "blocksTouches: true, like a lightweight modal", symbol: "lock.fill") {
                model.showBlocking()
            }
            ScenarioRow(title: "Tap callback", detail: "onTap receives the token and the stage", symbol: "hand.tap.fill") {
                model.showTappable()
            }
        }

        Section("Progress and variants") {
            ScenarioRow(title: "Upload with progress", detail: "Live updates, Cancel button, success stage", symbol: "arrow.up.circle.fill") {
                model.simulateUpload(minimizable: false)
            }
            ScenarioRow(title: "Minimizable upload", detail: "Tap the banner to minimize it, tap again to restore", symbol: "arrow.down.right.and.arrow.up.left") {
                model.simulateUpload(minimizable: true)
            }
            ScenarioRow(title: "Automatic placement", detail: "The minimized pill avoids a floating + button; force compact mode", symbol: "rectangle.portrait.bottomright.inset.filled") {
                model.showsPlacementDemo = true
            }
            ScenarioRow(title: "Minimizing tab bar", detail: "The pill follows a tab bar that collapses on scroll (iOS 26)", symbol: "dock.rectangle") {
                model.showsTabBarDemo = true
            }
            ScenarioRow(title: "Indeterminate HUD", detail: "Blocking spinner that turns into a success message", symbol: "arrow.triangle.2.circlepath") {
                model.showHUD()
            }
        }
    }
}
