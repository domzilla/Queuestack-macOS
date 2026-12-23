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

/// Per-window state for selection, editing, filtering, and search
@Observable
@MainActor
final class WindowState {
    // MARK: - Shared Services

    let services: AppServices

    // MARK: - Selection State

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

    // MARK: - Body Editing State

    /// The item whose body is currently being edited, as last read from disk
    private(set) var editingBodyItem: Item?
    /// Kept separately because the project may get deselected or removed while there are unsaved changes
    private var editingProjectState: ProjectState?
    /// The current body text being edited
    var editingBodyText: String = ""
    /// The last saved body text (to detect unsaved changes)
    private(set) var savedBodyText: String = ""
    /// Whether saving would replace a body that was changed externally since the editing started
    private(set) var hasConflictingBodyChanges = false

    var editingBodyItemID: String? {
        self.editingBodyItem?.id
    }

    /// The current state of the edited item, or its last known state if its file was deleted externally
    var currentEditingItem: Item? {
        guard let editingBodyItem = self.editingBodyItem else { return nil }
        return self.editingProjectState?.item(withID: editingBodyItem.id) ?? editingBodyItem
    }

    var hasUnsavedBodyChanges: Bool {
        self.editingBodyItem != nil && self.editingBodyText != self.savedBodyText
    }

    // MARK: - Presentation State

    enum Sheet: String, Identifiable {
        case newItem
        case newTemplate

        var id: Self {
            self
        }
    }

    var presentedSheet: Sheet?

    /// Description of the last failed operation, shown in an alert
    var errorMessage: String?

    func presentError(_ error: any Error) {
        DZErrorLog(error)
        self.errorMessage = error.localizedDescription
    }

    // MARK: - Filter State

    var filter = ItemFilter()

    // MARK: - Global Search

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

    /// Item to select after project change (for navigation from global search)
    private var pendingItemID: String?

    /// The project ID this window is currently watching (for ref-counted cleanup).
    /// Marked nonisolated(unsafe) to allow cleanup in deinit.
    @ObservationIgnored private nonisolated(unsafe) var watchedProjectID: UUID?

    struct GlobalSearchResult: Identifiable {
        let id = UUID()
        let project: Project
        let items: [Item]
    }

    // MARK: - Initialization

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

    // MARK: - Computed Properties

    var selectedProject: Project? {
        guard let id = self.selectedProjectID else { return nil }
        return self.services.projects.sidebarTree.findProject(id: id)
    }

    var currentProjectState: ProjectState? {
        guard let project = self.selectedProject else { return nil }
        return self.services.projectState.state(for: project)
    }

    var selectedItem: Item? {
        guard
            let itemID = self.selectedItemID,
            let projectState = self.currentProjectState else { return nil }
        return projectState.item(withID: itemID)
    }

    var filteredItems: [Item] {
        guard let projectState = self.currentProjectState else { return [] }

        let items: [Item] = switch self.filter.mode {
        case .open:
            projectState.openItems
        case .closed:
            projectState.closedItems
        case .templates:
            projectState.templateItems
        }

        return items.filter { self.filter.matches($0) }.sorted { $0.id < $1.id }
    }

    var allProjects: [Project] {
        self.services.allProjects
    }

    // MARK: - Project Management

    func selectProject(_ project: Project) {
        self.selectedProjectID = project.id
    }

    func clearItemSelection() {
        self.selectedItemID = nil
    }

    /// Call this when the selected item was loaded or changed on disk (use .onChange in views)
    func handleSelectedItemChange() {
        guard let item = self.selectedItem else { return }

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

    // MARK: - Body Editing

    /// Start editing an item's body
    func startEditingBody(for item: Item) {
        self.editingBodyItem = item
        self.editingProjectState = self.currentProjectState
        self.editingBodyText = item.body
        self.savedBodyText = item.body
        self.hasConflictingBodyChanges = false
    }

    /// Save the current body changes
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

    /// Discard body changes and revert to saved state
    func discardBodyChanges() {
        self.hasConflictingBodyChanges = false
        self.editingBodyText = self.savedBodyText
    }

    /// Clear body editing state (when switching items after save/discard)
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

        // Use pending item from global search navigation, or clear selection
        if let pending = self.pendingItemID {
            self.selectedItemID = pending
            self.pendingItemID = nil
        } else {
            self.selectedItemID = nil
        }

        // Stop watching previous project for this window
        if let oldID = self.watchedProjectID {
            self.services.projectState.stopWatching(projectID: oldID)
            self.watchedProjectID = nil
        }

        // Start watching new project
        if let project = self.selectedProject {
            DZLog("Selected project: \(project.name) at \(project.path.path)")
            self.services.projectState.startWatching(project: project)
            self.watchedProjectID = project.id

            // Always reload items to ensure fresh data (external tools may have modified files)
            let state = self.services.projectState.state(for: project)
            Task {
                await state.loadItems()
            }
        } else {
            DZLog("No project selected")
        }
    }

    // MARK: - Global Search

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
                let items: [Item]
                switch self.globalSearchScope {
                case .open:
                    items = try await self.services.service.search(query: query, in: project, closed: false)
                case .closed:
                    items = try await self.services.service.search(query: query, in: project, closed: true)
                case .template:
                    // CLI doesn't support template search, filter client-side
                    let allTemplates = try await self.services.service.listTemplates(in: project)
                    items = allTemplates.filter {
                        $0.title.localizedCaseInsensitiveContains(query)
                            || $0.body.localizedCaseInsensitiveContains(query)
                    }
                }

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
        if self.selectedProjectID == project.id {
            // Same project: directly select the item
            self.selectedItemID = item.id
        } else {
            // Different project: use pending mechanism (onChange will consume it)
            self.pendingItemID = item.id
            self.selectedProjectID = project.id
        }
    }

    // MARK: - Item Operations

    func createItem(title: String, labels: [String], category: String?, asTemplate: Bool) async throws {
        guard let projectState = self.currentProjectState else { return }
        let item = try await projectState.createItem(
            title: title,
            labels: labels,
            category: category,
            asTemplate: asTemplate
        )
        if asTemplate {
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
}
