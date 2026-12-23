//
//  WindowContent.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 23/12/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import SwiftUI

struct WindowContent: View {
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @Bindable var windowState: WindowState

    var body: some View {
        self.splitView
            .background(WindowReader { self.windowState.window = $0 })
            .searchable(
                text: self.$windowState.globalSearchQuery,
                placement: .sidebar,
                prompt: String(localized: "Search all projects…", comment: "Global search placeholder")
            )
            .task(id: self.searchTaskID) {
                do {
                    // Wait until the user pauses typing
                    try await Task.sleep(for: .milliseconds(300))
                    await self.windowState.performGlobalSearch()
                } catch {
                    // Task cancelled (user typed more) - no action needed
                }
            }
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    self.newItemButton
                }
                ToolbarItem(placement: .navigation) {
                    self.refreshButton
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
                self.closingDialogButtons
            } message: {
                Text(String(
                    localized: "Do you want to save your changes?",
                    comment: "Unsaved changes alert message"
                ))
            }
    }

    // MARK: Private

    /// Combined ID for search task - triggers re-search when query or scope changes
    private var searchTaskID: String {
        "\(self.windowState.globalSearchQuery)|\(self.windowState.globalSearchScope.rawValue)"
    }

    private var splitView: some View {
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
    }

    private var newItemButton: some View {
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

    private var refreshButton: some View {
        let isRefreshing = self.windowState.currentProjectState?.isRefreshing == true

        return Button {
            Task { await self.windowState.refresh() }
        } label: {
            Image(systemName: "arrow.clockwise")
                .opacity(isRefreshing ? 0 : 1)
                .overlay {
                    if isRefreshing {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityHidden(true)
                    }
                }
        }
        .disabled(!self.windowState.canRefresh)
        .help(String(localized: "Refresh local and remote items", comment: "Tooltip for refresh button"))
        .accessibilityLabel(Text(
            "Refresh",
            tableName: "Accessibility",
            bundle: .main,
            comment: "Accessibility label for the toolbar button that reloads local and remote items"
        ))
        .accessibilityValue(
            isRefreshing ? Text(
                "In progress",
                tableName: "Accessibility",
                bundle: .main,
                comment: "Accessibility value of the refresh button while a refresh is running"
            ) : Text(verbatim: "")
        )
        .accessibilityIdentifier("WindowContent.refreshButton")
    }

    @ViewBuilder
    private var closingDialogButtons: some View {
        Button(String(localized: "Save", comment: "Save button")) {
            self.windowState.saveBodyChangesBeforeClosing()
        }
        .accessibilityIdentifier("WindowContent.saveBeforeClosingButton")
        Button(String(localized: "Discard", comment: "Discard button"), role: .destructive) {
            self.windowState.discardBodyChanges()
        }
        .accessibilityIdentifier("WindowContent.discardBeforeClosingButton")
    }
}

#Preview {
    let services = AppServices()
    WindowContent(windowState: WindowState(services: services))
        .environment(services)
}
