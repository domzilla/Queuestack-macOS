//
//  ProjectState.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import DZFoundation
import Foundation

/// State for a single project's items
@Observable
@MainActor
final class ProjectState {
    let project: Project

    private(set) var openItems: [Item] = []
    private(set) var closedItems: [Item] = []
    private(set) var templateItems: [Item] = []
    private(set) var labels: [String] = []
    private(set) var categories: [String] = []

    private(set) var isLoading = false
    private(set) var error: (any Error)?

    private let service: Service

    /// Set if something changed during a load, which may have listed the files before
    private var needsReload = false

    /// Labels fetched from the CLI (includes labels with no active items).
    private var cliLabels: [String] = []

    /// Categories fetched from the CLI (includes empty categories from directory structure).
    private var cliCategories: [String] = []

    init(project: Project, service: Service) {
        self.project = project
        self.service = service
    }

    // MARK: - All Items

    var allItems: [Item] {
        self.openItems + self.closedItems + self.templateItems
    }

    func item(withID id: String) -> Item? {
        self.allItems.first { $0.id == id }
    }

    // MARK: - Loading

    func loadItems() async {
        guard !self.isLoading else {
            self.needsReload = true
            return
        }

        self.isLoading = true
        repeat {
            self.needsReload = false
            await self.load()
        } while self.needsReload
        self.isLoading = false
    }

    private func load() async {
        DZLog("load() starting for project: \(self.project.name)")
        self.error = nil

        do {
            async let labels = self.service.listLabels(in: self.project)
            async let categories = self.service.listCategories(in: self.project)
            self.cliLabels = await (try? labels) ?? []
            self.cliCategories = await (try? categories) ?? []

            let items = try await self.service.loadAllItems(in: self.project)
            self.templateItems = items.filter(\.isTemplate)
            self.openItems = items.filter { !$0.isTemplate && $0.status == .open }
            self.closedItems = items.filter { !$0.isTemplate && $0.status == .closed }
            self.updateLabelsAndCategories()
        } catch {
            self.error = error
            DZErrorLog(error)
        }

        DZLog("load() finished with \(self.allItems.count) items")
    }

    /// Refresh only specific items that changed (incremental update).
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

    /// Adds the item or replaces its previous version, which may have had another status
    private func store(_ item: Item) {
        self.removeItem { $0.id == item.id }

        if item.isTemplate {
            self.templateItems.append(item)
        } else if item.status == .closed {
            self.closedItems.append(item)
        } else {
            self.openItems.append(item)
        }
    }

    private func removeItem(where matches: (Item) -> Bool) {
        self.needsReload = self.isLoading
        self.openItems.removeAll(where: matches)
        self.closedItems.removeAll(where: matches)
        self.templateItems.removeAll(where: matches)
    }

    private func updateLabelsAndCategories() {
        self.labels = Set(self.cliLabels).union(self.allItems.flatMap(\.labels)).sorted()
        self.categories = Set(self.cliCategories).union(self.allItems.compactMap(\.category)).sorted()
    }

    // MARK: - Item Operations

    func createItem(title: String, labels: [String], category: String?, asTemplate: Bool) async throws -> Item {
        let item = try await self.service.createItem(
            title: title,
            labels: labels,
            category: category,
            asTemplate: asTemplate,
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

    // MARK: - Attachments

    func addAttachments(_ attachments: [String], to item: Item) async throws {
        try await self.service.addAttachments(attachments, to: item, in: self.project)
        self.refreshItems(at: [item.filePath.path])
    }

    func removeAttachments(_ attachments: [String], from item: Item) async throws {
        try await self.service.removeAttachments(attachments, from: item, in: self.project)
        self.refreshItems(at: [item.filePath.path])
    }
}
