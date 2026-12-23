//
//  ProjectState.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import DZFoundation
import Foundation

@Observable
@MainActor
final class ProjectState {
    let project: Project

    private(set) var openItems: [Item] = []
    private(set) var closedItems: [Item] = []
    private(set) var templateItems: [Item] = []

    /// Items of any status that only exist on the git remote. They can't be changed.
    private(set) var remoteItems: [Item] = []

    private(set) var labels: [String] = []
    private(set) var categories: [String] = []

    private(set) var error: (any Error)?

    private(set) var hasLoaded = false

    /// Whether a refresh requested by the user is running, as opposed to one in the background
    private(set) var isRefreshing = false

    private let service: Service

    private static let fetchInterval: Duration = .seconds(60)

    private var closedOnRemoteIDs: Set<String> = []
    private var runningLoad: Task<Void, Never>?
    private var runningFetch: Task<Void, any Error>?

    /// When the last fetch was started, even if it failed
    private var lastFetch: ContinuousClock.Instant?

    /// Set if something changed during a load, which may have listed the files before
    private var shouldReload = false

    /// Labels fetched from the CLI (includes labels with no active items).
    private var cliLabels: [String] = []

    /// Categories fetched from the CLI (includes empty categories from directory structure).
    private var cliCategories: [String] = []

    init(project: Project, service: Service) {
        self.project = project
        self.service = service
    }

    // MARK: Accessors

    var isLoading: Bool {
        self.runningLoad != nil
    }

    /// All local items
    var allItems: [Item] {
        self.openItems + self.closedItems + self.templateItems
    }

    // MARK: Public

    func item(withID id: String) -> Item? {
        (self.allItems + self.remoteItems).first { $0.id == id }
    }

    func remoteStatus(of item: Item) -> RemoteStatus? {
        if item.isRemote {
            return .remoteOnly
        }
        return item.status == .open && self.closedOnRemoteIDs.contains(item.id) ? .closedOnRemote : nil
    }

    func loadItems() async {
        if let runningLoad = self.runningLoad {
            self.shouldReload = true
            return await runningLoad.value
        }

        let load = Task {
            repeat {
                self.shouldReload = false
                await self.load()
            } while self.shouldReload
            self.runningLoad = nil
        }
        self.runningLoad = load
        await load.value
    }

    /// Reloads the local items and fetches the remote ones, no matter when that was done last
    func refresh() async throws {
        self.isRefreshing = true
        defer { self.isRefreshing = false }

        await self.loadItems()
        if let error = self.error {
            throw error
        }
        try await self.fetchRemoteItems()
    }

    /// Fetches in the background, unless that was done within the last minute
    func fetchRemoteItemsIfNeeded() async {
        // The local items come first
        guard !self.isLoading else { return }
        if let lastFetch = self.lastFetch, lastFetch.duration(to: .now) < Self.fetchInterval {
            return
        }

        do {
            try await self.fetchRemoteItems()
        } catch {
            DZErrorLog(error)
        }
    }

    /// Has to be called before the app quits, as the CLI would go on until its timeout
    func cancelFetch() {
        self.runningFetch?.cancel()
    }

    /// Adds search results, which can be newer than the last loaded items if something else fetched them
    func addRemoteItems(_ items: [Item]) {
        let ids = Set(items.map(\.id))
        self.setRemoteItems(
            self.remoteItems.filter { !ids.contains($0.id) } + items,
            closedOnRemoteIDs: self.closedOnRemoteIDs
        )
        self.updateLabelsAndCategories()
    }

    func refreshItems(at paths: [String]) {
        for path in paths {
            if FileManager.default.fileExists(atPath: path) {
                do {
                    try self.store(self.service.readItem(at: URL(filePath: path), in: self.project))
                } catch {
                    DZErrorLog(error)
                }
            } else {
                self.removeItem { $0.filePath.path == path }
            }
        }
        self.updateLabelsAndCategories()
    }

    func createItem(title: String, labels: [String], category: String?, isTemplate: Bool) async throws -> Item {
        let item = try await self.service.createItem(
            title: title,
            labels: labels,
            category: category,
            isTemplate: isTemplate,
            in: self.project
        )
        self.store(item)
        self.updateLabelsAndCategories()
        return item
    }

    func update(_ item: Item, title: String, labels: Set<String>, category: String?) async throws {
        try await self.store(self.service.update(
            item,
            title: title,
            labels: labels,
            category: category,
            in: self.project
        ))
        self.updateLabelsAndCategories()
    }

    func updateBody(of item: Item, to newBody: String) throws {
        try self.store(self.service.updateBody(of: item, to: newBody, in: self.project))
    }

    func closeItem(_ item: Item) async throws {
        try await self.store(self.service.close(item: item, in: self.project))
    }

    func reopenItem(_ item: Item) async throws {
        try await self.store(self.service.reopen(item: item, in: self.project))
    }

    func trashItem(_ item: Item) throws {
        try FileManager.default.trashItem(at: item.filePath, resultingItemURL: nil)
        self.removeItem { $0.id == item.id }
        self.updateLabelsAndCategories()

        if FileManager.default.fileExists(atPath: item.attachmentsDirectoryURL.path) {
            try FileManager.default.trashItem(at: item.attachmentsDirectoryURL, resultingItemURL: nil)
        }
    }

    func addAttachments(_ attachments: [String], to item: Item) async throws {
        try await self.service.addAttachments(attachments, to: item, in: self.project)
        self.refreshItems(at: [item.filePath.path])
    }

    func removeAttachments(_ attachments: [String], from item: Item) async throws {
        try await self.service.removeAttachments(attachments, from: item, in: self.project)
        self.refreshItems(at: [item.filePath.path])
    }

    // MARK: Private

    private func load() async {
        DZLog("load() starting for project: \(self.project.name)")
        self.error = nil

        do {
            async let labels = self.service.listLabels(in: self.project)
            async let categories = self.service.listCategories(in: self.project)
            self.cliLabels = await (try? labels) ?? []
            self.cliCategories = await (try? categories) ?? []

            let items = try await self.service.loadAllItems(in: self.project)
            self.openItems = items.filter { $0.mode == .open }
            self.closedItems = items.filter { $0.mode == .closed }
            self.templateItems = items.filter { $0.mode == .templates }
            self.setRemoteItems(self.remoteItems, closedOnRemoteIDs: self.closedOnRemoteIDs)
            self.updateLabelsAndCategories()
            self.hasLoaded = true
        } catch {
            self.error = error
            DZErrorLog(error)
        }

        DZLog("load() finished with \(self.allItems.count) items")
    }

    /// Only one fetch runs at a time. If there is one already, this waits for its result.
    private func fetchRemoteItems() async throws {
        if let runningFetch = self.runningFetch {
            return try await runningFetch.value
        }

        self.lastFetch = .now
        let fetch = Task {
            defer { self.runningFetch = nil }
            // Shows what is known already, as fetching can take long or fail
            try await self.loadRemoteItems(shouldFetch: false)
            try await self.loadRemoteItems(shouldFetch: true)
        }
        self.runningFetch = fetch
        try await fetch.value
    }

    private func loadRemoteItems(shouldFetch: Bool) async throws {
        let items = try await self.service.loadRemoteItems(in: self.project, shouldFetch: shouldFetch)
        self.setRemoteItems(items, closedOnRemoteIDs: Set(items.filter { $0.status == .closed }.map(\.id)))
        self.updateLabelsAndCategories()
    }

    /// Local items replace their remote versions. Closed ones aren't flagged if they are reopened.
    private func setRemoteItems(_ items: [Item], closedOnRemoteIDs: Set<String>) {
        // Assigned once instead of changed in place, so that views only update if there is a difference
        let localIDs = Set(self.allItems.map(\.id))
        self.remoteItems = items.filter { !localIDs.contains($0.id) }
        self.closedOnRemoteIDs = closedOnRemoteIDs.subtracting(self.closedItems.map(\.id))
    }

    /// Adds the item or replaces its previous version, which may have had another status
    private func store(_ item: Item) {
        self.removeItem { $0.id == item.id }

        switch item.mode {
        case .open:
            self.openItems.append(item)
        case .closed:
            self.closedItems.append(item)
            self.closedOnRemoteIDs.remove(item.id)
        case .templates:
            self.templateItems.append(item)
        }
        self.remoteItems.removeAll { $0.id == item.id }
    }

    private func removeItem(where matches: (Item) -> Bool) {
        self.shouldReload = self.isLoading
        self.openItems.removeAll(where: matches)
        self.closedItems.removeAll(where: matches)
        self.templateItems.removeAll(where: matches)
    }

    private func updateLabelsAndCategories() {
        let items = self.allItems + self.remoteItems
        self.labels = Set(self.cliLabels).union(items.flatMap(\.labels)).sorted()
        self.categories = Set(self.cliCategories).union(items.compactMap(\.category)).sorted()
    }
}
