//
//  ItemListView.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import SwiftUI

struct ItemListView: View {
    @Environment(WindowState.self) private var windowState

    var body: some View {
        VStack(spacing: 0) {
            if let projectState = self.windowState.currentProjectState {
                self.itemListContent(projectState)
            } else {
                Color.clear
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle(self.windowState.selectedProject?.name ?? String(
            localized: "Queuestack",
            comment: "Window and tab title if no project is selected"
        ))
        .navigationSubtitle(self.windowState.selectedProject?.path.path ?? "")
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 0) {
                ItemListHeader()
                Divider()
            }
        }
    }

    // MARK: Private

    @ViewBuilder
    private func itemListContent(_ projectState: ProjectState) -> some View {
        // Reloading keeps the items on screen, and with them any sheet presented by the table
        if projectState.isLoading, !projectState.hasLoaded {
            self.loadingView
        } else if let error = projectState.error, projectState.allItems.isEmpty {
            self.errorView(error)
        } else if self.windowState.filteredItems.isEmpty {
            self.emptyStateView
        } else {
            ItemTable()
        }
    }

    private var loadingView: some View {
        VStack {
            Spacer()
            ProgressView()
                .controlSize(.large)
                .accessibilityLabel(Text(
                    "Loading items",
                    tableName: "Accessibility",
                    bundle: .main,
                    comment: "Accessibility label for the progress indicator shown while the items are loading"
                ))
                .accessibilityIdentifier("ItemListView.loadingProgressView")
            Text(String(localized: "Loading items…", comment: "Loading indicator text"))
                .foregroundStyle(.secondary)
                .padding(.top, 8)
                .accessibilityIdentifier("ItemListView.loadingLabel")
            Spacer()
        }
    }

    private func errorView(_ error: any Error) -> some View {
        ContentUnavailableView {
            SwiftUI.Label(
                String(localized: "Couldn’t Load Items", comment: "Title shown when a project can't be loaded"),
                systemImage: "exclamationmark.triangle"
            )
        } description: {
            Text(error.localizedDescription)
        }
        .accessibilityIdentifier("ItemListView.errorView")
    }

    private var emptyStateView: some View {
        ContentUnavailableView {
            SwiftUI.Label(
                self.emptyStateTitle,
                systemImage: self.emptyStateIcon
            )
        } description: {
            Text(self.emptyStateDescription)
        }
        .accessibilityIdentifier("ItemListView.emptyStateView")
    }

    private var isFiltering: Bool {
        !self.windowState.filter.searchQuery.isEmpty
            || self.windowState.filter.activeCategory != nil
            || !self.windowState.filter.labels.isEmpty
    }

    private var emptyStateTitle: String {
        if self.isFiltering {
            return String(localized: "No Results", comment: "Empty search results title")
        }
        switch self.windowState.filter.mode {
        case .open:
            return String(localized: "No Open Items", comment: "Empty open items title")
        case .closed:
            return String(localized: "No Closed Items", comment: "Empty closed items title")
        case .templates:
            return String(localized: "No Templates", comment: "Empty templates title")
        }
    }

    private var emptyStateIcon: String {
        if self.isFiltering {
            return "magnifyingglass"
        }
        switch self.windowState.filter.mode {
        case .open:
            return "tray"
        case .closed:
            return "archivebox"
        case .templates:
            return "doc.on.doc"
        }
    }

    private var emptyStateDescription: String {
        if !self.windowState.filter.searchQuery.isEmpty {
            return String(localized: "No items match your search query.", comment: "Empty search results description")
        }
        if !self.windowState.filter.labels.isEmpty {
            return String(
                localized: "No items match the selected filters.",
                comment: "Empty list description if a label filter is active, maybe along with a category filter"
            )
        }
        if let category = self.windowState.filter.activeCategory {
            return String(
                localized: "No items in the category “\(category)”.",
                comment: "Empty list description if a category filter is active"
            )
        }
        switch self.windowState.filter.mode {
        case .open:
            return String(localized: "Create a new item to get started.", comment: "Empty open items description")
        case .closed:
            return String(localized: "Closed items will appear here.", comment: "Empty closed items description")
        case .templates:
            return String(
                localized: "Create a template using File > New Template.",
                comment: "Empty templates description"
            )
        }
    }
}

#Preview {
    ItemListView()
        .environment(WindowState(services: AppServices()))
}
