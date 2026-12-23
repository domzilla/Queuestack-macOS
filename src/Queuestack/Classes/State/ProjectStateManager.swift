//
//  ProjectStateManager.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import DZFoundation
import Foundation

@Observable
@MainActor
final class ProjectStateManager {
    private(set) var states: [UUID: ProjectState] = [:]
    private let service: Service

    /// Per-project file watchers with reference counting.
    /// Multiple windows viewing the same project share a single watcher.
    private var watchers: [UUID: FSEventWatcher] = [:]

    private var watcherRefCounts: [UUID: Int] = [:]

    init(service: Service) {
        self.service = service
    }

    // MARK: Public

    func state(for project: Project) -> ProjectState {
        if let existing = self.states[project.id] {
            return existing
        }

        let state = ProjectState(project: project, service: self.service)
        self.states[project.id] = state
        return state
    }

    func startWatching(project: Project) {
        let id = project.id
        let currentCount = self.watcherRefCounts[id, default: 0]
        self.watcherRefCounts[id] = currentCount + 1

        if self.watchers[id] != nil {
            DZLog("startWatching: incremented ref count for \(project.name) to \(currentCount + 1)")
            return
        }

        let watcher = FSEventWatcher()
        self.watchers[id] = watcher

        watcher.start(path: project.stackURL) { [weak self] change in
            guard let state = self?.states[id] else { return }
            switch change {
            case let .items(paths):
                state.refreshItems(at: paths)
            case .directories:
                Task { await state.loadItems() }
            }
        }
    }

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
