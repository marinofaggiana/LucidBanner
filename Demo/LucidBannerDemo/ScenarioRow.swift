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
                    Text(title)
                        .foregroundStyle(.primary)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: symbol)
            }
        }
    }
}
