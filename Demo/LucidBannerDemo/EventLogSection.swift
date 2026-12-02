//
//  EventLogSection.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//

import SwiftUI

/// List section showing the most recent demo events (tokens, callbacks, checks).
struct EventLogSection: View {
    @EnvironmentObject private var model: BannerDemoModel

    /// Maximum number of entries shown; `nil` shows all.
    var limit: Int?

    private var entries: [DemoLogEntry] {
        guard let limit else { return model.log }
        return Array(model.log.prefix(limit))
    }

    var body: some View {
        Section {
            if entries.isEmpty {
                Text("No events yet")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(entries) { entry in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.text)
                            .font(.callout.monospaced())
                        Text(entry.date, format: .dateTime.hour().minute().second())
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        } header: {
            HStack {
                Text("Event log")
                Spacer()
                if !model.log.isEmpty {
                    Button("Clear") {
                        model.clearLog()
                    }
                    .font(.caption)
                }
            }
        }
    }
}
