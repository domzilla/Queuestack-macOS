//
//  ProjectStateManager.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import DZFoundation
import Foundation

/// Manages ProjectState instances for multiple projects
@Observable
@MainActor
final class ProjectStateManager {
    private var states: [UUID: ProjectState] = [:]
    private let service: Service

    /// Per-project file watchers with reference counting.
    /// Multiple windows viewing the same project share a single watcher.
    private var watchers: [UUID: FSEventWatcher] = [:]
    private var watcherRefCounts: [UUID: Int] = [:]

    init(service: Service) {
        self.service = service
    }

    /// Get or create state for a project
    func state(for project: Project) -> ProjectState {
        if let existing = self.states[project.id] {
            return existing
        }

        let state = ProjectState(project: project, service: self.service)
        self.states[project.id] = state
        return state
    }

    /// Remove cached state for a project
    func removeState(for projectID: UUID) {
        self.states.removeValue(forKey: projectID)
        // Force-stop watcher regardless of ref count (project is being removed)
        self.watchers[projectID]?.stop()
        self.watchers.removeValue(forKey: projectID)
        self.watcherRefCounts.removeValue(forKey: projectID)
    }

    /// Start watching a project for file changes.
    /// Multiple callers can watch the same project; a single FSEventWatcher
    /// is shared and released when the last caller stops watching.
    func startWatching(project: Project) {
        let id = project.id
        let currentCount = self.watcherRefCounts[id, default: 0]
        self.watcherRefCounts[id] = currentCount + 1

        // If already watching this project, just increment ref count
        if self.watchers[id] != nil {
            DZLog("startWatching: incremented ref count for \(project.name) to \(currentCount + 1)")
            return
        }

        // Create new watcher for this project
        let watcher = FSEventWatcher()
        self.watchers[id] = watcher

        watcher.start(path: project.stackURL) { [weak self] changedPaths in
            guard let self else { return }
            DZLog("File change detected for \(changedPaths.count) file(s)")
            if let state = self.states[id] {
                state.refreshItems(at: changedPaths)
            }
        }
    }

    /// Stop watching a project for file changes.
    /// Decrements the reference count; the watcher is stopped only when
    /// no more callers are watching.
    func stopWatching(projectID: UUID) {
        guard let currentCount = self.watcherRefCounts[projectID], currentCount > 0 else {
            return
        }

        let newCount = currentCount - 1
        if newCount == 0 {
            self.watcherRefCounts.removeValue(forKey: projectID)
            self.watchers[projectID]?.stop()
            self.watchers.removeValue(forKey: projectID)
            DZLog("stopWatching: stopped watcher for project \(projectID)")
        } else {
            self.watcherRefCounts[projectID] = newCount
            DZLog("stopWatching: decremented ref count for project \(projectID) to \(newCount)")
        }
    }
}
