//
//  ProjectManager.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import DZFoundation
import Foundation
import SwiftUI

/// Persists sidebar tree structure (projects and groups)
@Observable
@MainActor
final class ProjectManager {
    // MARK: - Stored Properties

    var sidebarTree: [SidebarNode] {
        didSet {
            self.saveSidebarTree()
        }
    }

    /// Error from loading the sidebar tree (shown to user on launch)
    var loadError: (any Error)?

    // MARK: - Initialization

    init() {
        self.sidebarTree = []
        self.loadSidebarTree()
    }

    // MARK: - Sidebar Persistence

    private func loadSidebarTree() {
        guard let data = UserDefaults.standard.data(forKey: Keys.sidebarTree) else {
            self.sidebarTree = []
            return
        }

        do {
            let tree = try JSONDecoder().decode([SidebarNode].self, from: data)
            self.sidebarTree = self.removingDeletedProjects(from: tree)
            // The config files may have changed since the project was added
            self.sidebarTree.updateProjects { $0.resolveDirectories() }
        } catch {
            DZErrorLog(error)
            self.loadError = error
            // Keep persisted data intact — do not overwrite with empty array
        }
    }

    private func saveSidebarTree() {
        do {
            let encoder = JSONEncoder()
            let data = try encoder.encode(self.sidebarTree)
            UserDefaults.standard.set(data, forKey: Keys.sidebarTree)
        } catch {
            // Silently fail
        }
    }

    private func removingDeletedProjects(from nodes: [SidebarNode]) -> [SidebarNode] {
        nodes.compactMap { node in
            switch node {
            case let .project(project):
                return project.isDeleted ? nil : node
            case var .group(group):
                group.children = self.removingDeletedProjects(from: group.children)
                return .group(group)
            }
        }
    }

    // MARK: - Sidebar Operations

    func addProject(_ project: Project, toGroupWithID groupID: UUID? = nil) {
        let node = SidebarNode.project(project)
        self.sidebarTree.insertNode(node, inGroupWithID: groupID)
    }

    func addGroup(name: String) {
        let group = Group(name: name)
        let node = SidebarNode.group(group)
        self.sidebarTree.insertNode(node, inGroupWithID: nil)
    }

    func removeNode(id: UUID) {
        _ = self.sidebarTree.removeNode(id: id)
    }

    func renameNode(id: UUID, to newName: String) {
        self.updateNode(id: id) { node in
            switch node {
            case var .group(group):
                group.name = newName
                return .group(group)
            case var .project(project):
                project.name = newName
                return .project(project)
            }
        }
    }

    /// Move a node to a new location (handles circular group prevention)
    /// - Parameter index: The index before the node is removed from its current location
    func moveNode(id: UUID, toGroupWithID targetGroupID: UUID?, at index: Int) {
        // Prevent circular drops: can't drop a group into itself or its descendants
        if let targetGroupID, id == targetGroupID || self.sidebarTree.isAncestor(id, of: targetGroupID) {
            return
        }

        var targetIndex = index
        if self.sidebarTree.findParentID(of: id) == targetGroupID {
            let parent = targetGroupID.flatMap { self.sidebarTree.findNode(id: $0) }
            let siblings = parent?.children ?? self.sidebarTree
            if let currentIndex = siblings.indexOfNode(id: id), currentIndex < index {
                targetIndex -= 1
            }
        }

        var tree = self.sidebarTree
        guard let node = tree.removeNode(id: id) else { return }
        tree.insertNode(node, inGroupWithID: targetGroupID, at: targetIndex)
        self.sidebarTree = tree
    }

    /// Validates and adds a project from a URL, checking for duplicates and valid queuestack config
    /// - Parameters:
    ///   - url: The folder URL to add as a project
    ///   - groupID: Optional parent group ID to add the project into
    /// - Returns: The created Project
    /// - Throws: `ProjectAdditionError` if validation fails
    @discardableResult
    func validateAndAddProject(from url: URL, toGroupWithID groupID: UUID?) throws -> Project {
        guard !self.sidebarTree.containsProject(at: url) else {
            throw ProjectAdditionError.alreadyAdded(name: url.lastPathComponent)
        }

        let project = try Project.from(url: url)
        self.addProject(project, toGroupWithID: groupID)
        return project
    }

    private func updateNode(id: UUID, transform: (SidebarNode) -> SidebarNode) {
        self.sidebarTree = self.updateNodeRecursive(in: self.sidebarTree, id: id, transform: transform)
    }

    private func updateNodeRecursive(
        in nodes: [SidebarNode],
        id: UUID,
        transform: (SidebarNode) -> SidebarNode
    )
        -> [SidebarNode]
    {
        nodes.map { node in
            if node.id == id {
                return transform(node)
            }
            if case var .group(group) = node {
                group.children = self.updateNodeRecursive(in: group.children, id: id, transform: transform)
                return .group(group)
            }
            return node
        }
    }

    // MARK: - Keys

    private enum Keys {
        static let sidebarTree = "sidebarTree"
    }
}
