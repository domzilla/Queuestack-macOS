//
//  UserDefaults+Queuestack.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 23/12/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import Foundation

extension UserDefaults {
    /// Debug builds use the directory in the environment variable `QSSupportDirectory`, to keep tests off real projects
    static let queuestack: UserDefaults = {
        #if DEBUG
        if let path = ProcessInfo.processInfo.environment["QSSupportDirectory"] {
            guard
                path.hasPrefix("/"),
                (try? FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)) != nil,
                let defaults = UserDefaults(suiteName: "\(path)/defaults") else
            {
                // Not falling back to the user's projects
                fatalError("QSSupportDirectory has to be the absolute path of a usable directory")
            }
            return defaults
        }
        #endif
        return .standard
    }()
}
