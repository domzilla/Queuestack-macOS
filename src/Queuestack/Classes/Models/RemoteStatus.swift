//
//  RemoteStatus.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 23/12/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import Foundation

/// How an item differs from the git remote
enum RemoteStatus {
    case remoteOnly

    /// Still open locally
    case closedOnRemote

    // MARK: Accessors

    var imageName: String {
        switch self {
        case .remoteOnly:
            "cloud"
        case .closedOnRemote:
            "archivebox"
        }
    }
}
