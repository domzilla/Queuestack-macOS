//
//  SidebarExpansion.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 23/12/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import Foundation

/// Per-window expansion state of the groups
final class SidebarExpansion {
    var expandedGroupIDs: Set<UUID> = []
    /// Groups that have been seen, for detecting new ones. `nil` until loaded.
    var knownGroupIDs: Set<UUID>?
}
