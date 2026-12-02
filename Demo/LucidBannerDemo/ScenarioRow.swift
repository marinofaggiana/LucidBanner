//
//  ScenarioRow.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//

import SwiftUI

/// A tappable list row that runs a demo scenario.
struct ScenarioRow: View {
    let title: String
    let detail: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    // Explicit colors: inside a Button, hierarchical styles
                    // such as `.primary` resolve to the tint color.
                    Text(title)
                        .foregroundStyle(Color.primary)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
            } icon: {
                Image(systemName: symbol)
            }
        }
    }
}
