//
//  SidebarNode.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import Foundation

enum SidebarNode: Identifiable, Hashable, Codable {
    case group(Group)
    case project(Project)

    // MARK: Accessors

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

extension [SidebarNode] {
    // MARK: Accessors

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

    // MARK: Public

    func findNode(id: UUID) -> SidebarNode? {
        for node in self {
            if node.id == id { return node }
            if let found = node.children.findNode(id: id) {
                return found
            }
        }
        return nil
    }

    func findProject(id: UUID) -> Project? {
        self.findNode(id: id)?.project
    }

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

    /// `nil` if the node is at the root
    func findParentID(of nodeID: UUID) -> UUID? {
        for node in self {
            if node.id == nodeID {
                return nil // Found at this level, no parent in this scope
            }
            if case let .group(group) = node {
                if group.children.contains(where: { $0.id == nodeID }) {
                    return group.id
                }
                if let parentID = group.children.findParentID(of: nodeID) {
                    return parentID
                }
            }
        }
        return nil
    }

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

    func indexOfNode(id: UUID) -> Int? {
        self.firstIndex(where: { $0.id == id })
    }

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
