//
//  SidebarNode.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import Foundation

/// Represents either a group or a project in the sidebar tree
enum SidebarNode: Identifiable, Hashable, Codable {
    case group(Group)
    case project(Project)

    var id: UUID {
        switch self {
        case let .group(group):
            group.id
        case let .project(project):
            project.id
        }
    }

    var isGroup: Bool {
        if case .group = self { return true }
        return false
    }

    var isProject: Bool {
        if case .project = self { return true }
        return false
    }

    var group: Group? {
        if case let .group(g) = self { return g }
        return nil
    }

    var project: Project? {
        if case let .project(p) = self { return p }
        return nil
    }

    var children: [SidebarNode] {
        switch self {
        case let .group(group):
            group.children
        case .project:
            []
        }
    }
}

// MARK: - Tree Operations

extension [SidebarNode] {
    /// Find a node by ID anywhere in the tree
    func findNode(id: UUID) -> SidebarNode? {
        for node in self {
            if node.id == id { return node }
            if let found = node.children.findNode(id: id) {
                return found
            }
        }
        return nil
    }

    /// Find a project by ID anywhere in the tree
    func findProject(id: UUID) -> Project? {
        self.findNode(id: id)?.project
    }

    /// Get all projects in the tree (flattened)
    var allProjects: [Project] {
        self.flatMap { node -> [Project] in
            switch node {
            case let .group(group):
                group.children.allProjects
            case let .project(project):
                [project]
            }
        }
    }

    /// Remove a node by ID from anywhere in the tree
    mutating func removeNode(id: UUID) -> SidebarNode? {
        for i in self.indices {
            if self[i].id == id {
                return self.remove(at: i)
            }
            if case var .group(group) = self[i], let removed = group.children.removeNode(id: id) {
                self[i] = .group(group)
                return removed
            }
        }
        return nil
    }

    /// Find the parent group ID of a node (nil if at root)
    func findParentID(of nodeID: UUID) -> UUID? {
        for node in self {
            if node.id == nodeID {
                return nil // Found at this level, no parent in this scope
            }
            if case let .group(group) = node {
                // Check if the target is a direct child
                if group.children.contains(where: { $0.id == nodeID }) {
                    return group.id
                }
                // Recursively search in children
                if let parentID = group.children.findParentID(of: nodeID) {
                    return parentID
                }
            }
        }
        return nil
    }

    /// Check if nodeID is an ancestor of potentialDescendantID
    func isAncestor(_ nodeID: UUID, of potentialDescendantID: UUID) -> Bool {
        guard let node = self.findNode(id: nodeID), case let .group(group) = node else {
            return false
        }
        return group.children.findNode(id: potentialDescendantID) != nil
    }

    /// Insert a node into a group (or root if groupID is nil), at the end if there is no index
    mutating func insertNode(_ node: SidebarNode, inGroupWithID groupID: UUID?, at index: Int? = nil) {
        guard let groupID else {
            self.insert(node, at: Swift.min(Swift.max(index ?? self.count, 0), self.count))
            return
        }

        for i in self.indices {
            guard case var .group(group) = self[i] else { continue }
            group.children.insertNode(node, inGroupWithID: group.id == groupID ? nil : groupID, at: index)
            self[i] = .group(group)
            if group.id == groupID { return }
        }
    }

    /// Find the index of a node within its parent (or root)
    func indexOfNode(id: UUID) -> Int? {
        self.firstIndex(where: { $0.id == id })
    }

    /// Check if a project with the given path already exists
    func containsProject(at path: URL) -> Bool {
        self.allProjects.contains { $0.path == path }
    }

    mutating func updateProjects(_ update: (inout Project) -> Void) {
        for i in self.indices {
            switch self[i] {
            case var .project(project):
                update(&project)
                self[i] = .project(project)
            case var .group(group):
                group.children.updateProjects(update)
                self[i] = .group(group)
            }
        }
    }
}
