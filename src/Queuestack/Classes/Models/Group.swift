//
//  Group.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import Foundation

/// Exists only in the sidebar and has no filesystem representation
struct Group: Identifiable, Hashable, Codable {
    let id: UUID
    var name: String
    var children: [SidebarNode]

    init(
        id: UUID = UUID(),
        name: String,
        children: [SidebarNode] = []
    ) {
        self.id = id
        self.name = name
        self.children = children
    }
}
