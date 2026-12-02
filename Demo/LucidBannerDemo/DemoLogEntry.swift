//
//  DemoLogEntry.swift
//
//  Created by Marino Faggiana.
//  Licensed under the MIT License.
//

import Foundation

/// One line of the demo event log (tokens, callbacks, check results).
struct DemoLogEntry: Identifiable {
    let id = UUID()
    let date = Date()
    let text: String
}
