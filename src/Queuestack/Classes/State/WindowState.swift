//
//  WindowState.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import AppKit
import DZFoundation
import Foundation

@Observable
@MainActor
final class WindowState {
    let services: AppServices

    var selectedProjectID: UUID?

    var selectedItemID: String? {
        didSet {
            if self.selectedItemID != oldValue {
                self.selectedItemStatus = nil
            }
        }
    }

    /// Kept separately because a moved file can briefly disappear before it shows up at its new path.
    private var selectedItemStatus: Item.Status?

    /// The item whose body is currently being edited, as last read from disk
    private(set) var editingBodyItem: Item?

    /// Kept separately because the project may get deselected or removed while there are unsaved changes
    private var editingProjectState: ProjectState?

    var editingBodyText: String = ""
    private(set) var savedBodyText: String = ""

    /// Whether saving would replace a body that was changed externally since the editing started
    private(set) var hasConflictingBodyChanges = false

    enum Sheet: String, Identifiable {
        case newItem
        case newTemplate

        var id: Self {
            self
        }
    }

    var presentedSheet: Sheet?

    var errorMessage: String?

    var filter = ItemFilter()

    enum GlobalSearchScope: String, CaseIterable, Identifiable {
        case open
        case closed
        case template

        var id: String {
            self.rawValue
        }

        var localizedName: String {
            switch self {
            case .open:
                String(localized: "Open", comment: "Global search scope: open items")
            case .closed:
                String(localized: "Closed", comment: "Global search scope: closed items")
            case .template:
                String(localized: "Template", comment: "Global search scope: templates")
            }
        }
    }

    var globalSearchQuery = ""
    var globalSearchScope: GlobalSearchScope = .open
    var globalSearchResults: [GlobalSearchResult] = []
    var isGlobalSearching = false

    private var pendingItemID: String?

    /// The project ID this window is currently watching (for ref-counted cleanup).
    @ObservationIgnored private nonisolated(unsafe) var watchedProjectID: UUID?

    @ObservationIgnored weak var window: NSWindow?

    struct GlobalSearchResult: Identifiable {
        let id = UUID()
        let project: Project
        let items: [Item]
    }

    init(services: AppServices) {
        self.services = services
        services.windowStates.add(self)
    }

    deinit {
        if let watchedID = self.watchedProjectID {
            MainActor.assumeIsolated {
                self.services.projectState.stopWatching(projectID: watchedID)
            }
        }
    }

    // MARK: Accessors

    var editingBodyItemID: String? {
        self.editingBodyItem?.id
    }

    /// The current state of the edited item, or its last known state if its file was deleted externally
    var currentEditingItem: Item? {
        guard let editingBodyItem = self.editingBodyItem else { return nil }
        return self.editingProjectState?.allItems.first { $0.id == editingBodyItem.id } ?? editingBodyItem
    }

    /// Whether the local version is still being edited, although only the remote one is left. Undoing all changes
    /// doesn't end this, as they can be redone.
    var isEditingRemovedItem: Bool {
        guard let editingBodyItem = self.editingBodyItem, let selectedItem = self.selectedItem else { return false }
        return editingBodyItem.id == selectedItem.id && !editingBodyItem.isRemote && selectedItem.isRemote
    }

    var hasUnsavedBodyChanges: Bool {
        self.editingBodyItem != nil && self.editingBodyText != self.savedBodyText
    }

    /// Whether the window is neither hidden, minimized nor a background tab. Other windows may cover it.
    var isWindowVisible: Bool {
        guard let window = self.window, window.isVisible, !window.isMiniaturized, !NSApp.isHidden else { return false }
        return (window.tabGroup?.selectedWindow ?? window) == window
    }

    var selectedProject: Project? {
        guard let id = self.selectedProjectID else { return nil }
        return self.services.projects.sidebarTree.findProject(id: id)
    }

    var currentProjectState: ProjectState? {
        // Created when the selection changes, as this is read while rendering
        self.selectedProject.flatMap { self.services.projectState.states[$0.id] }
    }

    var selectedItem: Item? {
        guard
            let itemID = self.selectedItemID,
            let projectState = self.currentProjectState else { return nil }
        return projectState.item(withID: itemID)
    }

    var filteredItems: [Item] {
        guard let projectState = self.currentProjectState else { return [] }

        let remoteItems = projectState.remoteItems
        let items: [Item] = switch self.filter.mode {
        case .open:
            projectState.openItems + remoteItems.filter { !$0.isTemplate && $0.status == .open }
        case .closed:
            projectState.closedItems + remoteItems.filter { !$0.isTemplate && $0.status == .closed }
        case .templates:
            projectState.templateItems + remoteItems.filter(\.isTemplate)
        }

        return items.filter { self.filter.matches($0) }.sorted { $0.id < $1.id }
    }

    var canRefresh: Bool {
        self.currentProjectState?.isRefreshing == false
    }

    var allProjects: [Project] {
        self.services.allProjects
    }

    // MARK: Public

    func presentError(_ error: any Error) {
        DZErrorLog(error)
        self.errorMessage = error.localizedDescription
    }

    func selectProject(_ project: Project) {
        self.selectedProjectID = project.id
    }

    func clearItemSelection() {
        self.selectedItemID = nil
    }

    /// Call this when the selected item was loaded or changed on disk (use .onChange in views)
    func handleSelectedItemChange() {
        guard let item = self.selectedItem else { return }

        // The local file is gone. Unsaved changes still belong to it, not to the read-only remote version.
        if item.isRemote, item.id == self.editingBodyItemID, self.hasUnsavedBodyChanges {
            return
        }

        // The item was closed or reopened, e.g. by an external tool
        if let status = self.selectedItemStatus, status != item.status {
            self.clearItemSelection()
            return
        }
        self.selectedItemStatus = item.status

        if self.editingBodyItem == nil {
            self.startEditingBody(for: item)
        } else if self.editingBodyItemID == item.id {
            self.editingBodyItem = item

            // Reading a file trims its body, so differing only in outer whitespace isn't an external change
            guard item.body != Parser.trimmedBody(self.savedBodyText) else { return }

            if self.hasUnsavedBodyChanges {
                self.hasConflictingBodyChanges = true
            } else {
                self.editingBodyText = item.body
            }
            self.savedBodyText = item.body
        }
    }

    /// Forgets the item a cancelled project change was meant to select
    func cancelPendingNavigation() {
        self.pendingItemID = nil
    }

    func startEditingBody(for item: Item) {
        self.editingBodyItem = item
        self.editingProjectState = self.currentProjectState
        self.editingBodyText = item.body
        self.savedBodyText = item.body
        self.hasConflictingBodyChanges = false
    }

    /// - Returns: `false` if there still are unsaved changes because writing the file failed
    @discardableResult
    func saveBodyChanges() -> Bool {
        guard
            self.hasUnsavedBodyChanges,
            let item = self.currentEditingItem,
            let projectState = self.editingProjectState else { return !self.hasUnsavedBodyChanges }

        do {
            try projectState.updateBody(of: item, to: self.editingBodyText)
            self.savedBodyText = self.editingBodyText
            self.hasConflictingBodyChanges = false
            return true
        } catch {
            self.presentError(error)
            return false
        }
    }

    /// Save before the window closes, which can't be prevented anymore if it fails
    func saveBodyChangesBeforeClosing() {
        while !self.saveBodyChanges() {
            let alert = NSAlert()
            alert.messageText = String(
                localized: "Couldn’t Save Changes",
                comment: "Title of the alert if saving fails"
            )
            alert.informativeText = self.errorMessage ?? ""
            self.errorMessage = nil
            alert.addButton(withTitle: String(localized: "Try Again", comment: "Button to save again after a failure"))
                .setAccessibilityIdentifier("WindowState.saveAgainButton")
            alert.addButton(withTitle: String(
                localized: "Copy Text and Close",
                comment: "Button to copy text that can't be saved to the clipboard and close the window"
            ))
            .setAccessibilityIdentifier("WindowState.copyTextButton")

            if alert.runModal() == .alertSecondButtonReturn {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(self.editingBodyText, forType: .string)
                self.discardBodyChanges()
                return
            }
        }
    }

    func discardBodyChanges() {
        self.hasConflictingBodyChanges = false
        self.editingBodyText = self.savedBodyText
        // Catches up on a remote version that was ignored because of the changes
        self.handleSelectedItemChange()
    }

    func clearBodyEditing() {
        self.editingBodyItem = nil
        self.editingProjectState = nil
        self.editingBodyText = ""
        self.savedBodyText = ""
    }

    /// Call this when project selection changes (use .onChange in views)
    func handleProjectSelectionChange() {
        DZLog("handleProjectSelectionChange: selectedProjectID=\(String(describing: self.selectedProjectID))")

        // Categories belong to a project
        self.filter.category = nil

        if let pending = self.pendingItemID {
            self.selectedItemID = pending
            self.pendingItemID = nil
        } else {
            self.selectedItemID = nil
        }

        if let oldID = self.watchedProjectID {
            self.services.projectState.stopWatching(projectID: oldID)
            self.watchedProjectID = nil
        }

        if let project = self.selectedProject {
            DZLog("Selected project: \(project.name) at \(project.path.path)")
            self.services.projectState.startWatching(project: project)
            self.watchedProjectID = project.id

            // Always reload items to ensure fresh data (external tools may have modified files)
            let state = self.services.projectState.state(for: project)
            Task {
                await state.loadItems()
                self.services.fetchRemoteItems()
            }
        } else {
            DZLog("No project selected")
        }
    }

    /// Reloads the project's local and remote items on the user's request
    func refresh() async {
        do {
            try await self.currentProjectState?.refresh()
        } catch {
            self.presentError(error)
        }
    }

    func performGlobalSearch() async {
        let query = self.globalSearchQuery.trimmingCharacters(in: .whitespaces)
        DZLog("performGlobalSearch called with query: '\(query)' scope: \(self.globalSearchScope)")
        guard !query.isEmpty else {
            self.globalSearchResults = []
            self.isGlobalSearching = false
            return
        }

        self.isGlobalSearching = true
        var results: [GlobalSearchResult] = []

        for project in self.allProjects {
            do {
                async let remoteResults = self.searchRemoteItems(query: query, in: project)
                let localItems = switch self.globalSearchScope {
                case .open:
                    try await self.services.service.search(query: query, in: project, isClosed: false)
                case .closed:
                    try await self.services.service.search(query: query, in: project, isClosed: true)
                case .template:
                    try await self.templates(self.services.service.listTemplates(in: project), matching: query)
                }
                let remoteItems = await remoteResults
                // Not when selecting a result, as newer versions may have been loaded by then
                self.services.projectState.states[project.id]?.addRemoteItems(remoteItems)
                let items = (localItems + remoteItems).sorted { $0.id < $1.id }

                DZLog("Search in \(project.name): found \(items.count) items")
                if !items.isEmpty {
                    results.append(GlobalSearchResult(project: project, items: items))
                }
            } catch {
                DZErrorLog(error)
            }

            // The query or scope changed, so another search is running already
            guard !Task.isCancelled else { return }
        }

        DZLog("Global search complete: \(results.count) projects with results")
        self.globalSearchResults = results
        self.isGlobalSearching = false
    }

    func navigateToSearchResult(_ item: Item, in project: Project) {
        let projectState = self.services.projectState.state(for: project)
        if item.isRemote, projectState.item(withID: item.id) == nil {
            projectState.addRemoteItems([item])
        }

        if self.selectedProjectID == project.id {
            self.selectedItemID = item.id
        } else {
            self.pendingItemID = item.id
            self.selectedProjectID = project.id
        }
    }

    func createItem(title: String, labels: [String], category: String?, isTemplate: Bool) async throws {
        guard let projectState = self.currentProjectState else { return }
        let item = try await projectState.createItem(
            title: title,
            labels: labels,
            category: category,
            isTemplate: isTemplate
        )
        if isTemplate {
            self.filter.mode = .templates
        }
        self.selectedItemID = item.id
    }

    /// The selection is cleared when the item's status changes
    func close(_ item: Item) async {
        do {
            try await self.currentProjectState?.closeItem(item)
        } catch {
            self.presentError(error)
        }
    }

    /// The selection is cleared when the item's status changes
    func reopen(_ item: Item) async {
        do {
            try await self.currentProjectState?.reopenItem(item)
        } catch {
            self.presentError(error)
        }
    }

    func delete(_ item: Item) {
        do {
            try self.currentProjectState?.trashItem(item)
        } catch {
            self.presentError(error)
        }

        guard self.currentProjectState?.item(withID: item.id) == nil else { return }
        if self.editingBodyItemID == item.id {
            self.clearBodyEditing()
        }
        if self.selectedItemID == item.id {
            self.clearItemSelection()
        }
    }

    // MARK: Private

    /// The local results are shown even if this fails
    private func searchRemoteItems(query: String, in project: Project) async -> [Item] {
        do {
            return switch self.globalSearchScope {
            case .open:
                try await self.services.service.searchRemote(query: query, in: project, isClosed: false)
            case .closed:
                try await self.services.service.searchRemote(query: query, in: project, isClosed: true)
            case .template:
                try await self.templates(self.services.service.listRemoteTemplates(in: project), matching: query)
            }
        } catch {
            DZErrorLog(error)
            return []
        }
    }

    /// The CLI can't search templates
    private func templates(_ templates: [Item], matching query: String) -> [Item] {
        templates.filter {
            $0.title.localizedCaseInsensitiveContains(query) || $0.body.localizedCaseInsensitiveContains(query)
        }
    }
}
