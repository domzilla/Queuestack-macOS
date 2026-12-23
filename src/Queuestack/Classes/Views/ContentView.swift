//
//  ContentView.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import DZFoundation
import SwiftUI

struct ContentView: View {
    @Environment(AppServices.self) private var services
    @State private var windowState: WindowState?

    var body: some View {
        SwiftUI.Group {
            if let windowState {
                WindowContent(windowState: windowState)
                    .environment(windowState)
                    .focusedSceneValue(\.windowState, windowState)
            }
        }
        .task {
            if self.windowState == nil {
                self.windowState = WindowState(services: self.services)
            }
        }
    }
}

/// The actual window content, requiring an initialized WindowState
private struct WindowContent: View {
    @Bindable var windowState: WindowState

    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    /// Combined ID for search task - triggers re-search when query or scope changes
    private var searchTaskID: String {
        "\(self.windowState.globalSearchQuery)|\(self.windowState.globalSearchScope.rawValue)"
    }

    var body: some View {
        NavigationSplitView(columnVisibility: self.$columnVisibility) {
            ProjectSidebar()
                .navigationSplitViewColumnWidth(min: 200, ideal: 240, max: 350)
        } content: {
            ItemListView()
                .navigationSplitViewColumnWidth(min: 280, ideal: 350, max: 500)
        } detail: {
            ItemDetailView()
        }
        .navigationSplitViewStyle(.balanced)
        .searchable(
            text: self.$windowState.globalSearchQuery,
            placement: .sidebar,
            prompt: String(localized: "Search all projects...", comment: "Global search placeholder")
        )
        .task(id: self.searchTaskID) {
            // Debounce: wait 300ms before searching
            do {
                try await Task.sleep(for: .milliseconds(300))
                await self.windowState.performGlobalSearch()
            } catch {
                // Task cancelled (user typed more) - no action needed
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button {
                    self.windowState.presentedSheet = .newItem
                } label: {
                    Image(systemName: "plus")
                }
                .disabled(self.windowState.selectedProject == nil)
                .help(String(localized: "Create new item", comment: "Tooltip for new item button"))
                .accessibilityLabel(Text(
                    "New item",
                    tableName: "Accessibility",
                    bundle: .main,
                    comment: "Accessibility label for the toolbar button that creates a new item"
                ))
                .accessibilityIdentifier("WindowContent.newItemButton")
            }
        }
        .sheet(item: self.$windowState.presentedSheet) { sheet in
            NewItemSheet(isTemplate: sheet == .newTemplate)
        }
        .alert(
            String(localized: "Something Went Wrong", comment: "Title of the alert for a failed operation"),
            isPresented: Binding(
                get: { self.windowState.errorMessage != nil },
                set: { if !$0 { self.windowState.errorMessage = nil } }
            )
        ) {
            Button(String(localized: "OK", comment: "OK button"), role: .cancel) {}
                .accessibilityIdentifier("WindowContent.errorOKButton")
        } message: {
            Text(self.windowState.errorMessage ?? "")
        }
        .dismissalConfirmationDialog(
            String(localized: "Unsaved Changes", comment: "Unsaved changes alert title"),
            shouldPresent: self.windowState.hasUnsavedBodyChanges
        ) {
            Button(String(localized: "Save", comment: "Save button")) {
                self.windowState.saveBodyChangesBeforeClosing()
            }
            .accessibilityIdentifier("WindowContent.saveBeforeClosingButton")
            Button(String(localized: "Discard", comment: "Discard button"), role: .destructive) {
                self.windowState.discardBodyChanges()
            }
            .accessibilityIdentifier("WindowContent.discardBeforeClosingButton")
        } message: {
            Text(String(
                localized: "Do you want to save your changes?",
                comment: "Unsaved changes alert message"
            ))
        }
    }
}

#Preview {
    ContentView()
        .environment(AppServices())
}
