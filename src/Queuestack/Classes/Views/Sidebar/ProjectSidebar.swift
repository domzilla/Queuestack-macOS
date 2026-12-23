//
//  ProjectSidebar.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import DZFoundation
import SwiftUI
import UniformTypeIdentifiers

struct ProjectSidebar: View {
    @Environment(WindowState.self) private var windowState

    @State private var showingAddProjectPicker = false
    @State private var showingAddGroupSheet = false
    @State private var targetGroupID: UUID?
    @State private var showingUnsavedAlert = false
    @State private var pendingProjectID: UUID?
    @State private var showingProjectError = false
    @State private var projectErrorMessage = ""
    @State private var showingLoadError = false

    private var showSearchResults: Bool {
        !self.windowState.globalSearchQuery.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        @Bindable var windowState = self.windowState

        self.sidebarContent
            .navigationTitle(String(localized: "Projects", comment: "Sidebar title"))
            .fileImporter(
                isPresented: self.$showingAddProjectPicker,
                allowedContentTypes: [.folder]
            ) { result in
                self.handleAddProjectResult(result)
            }
            .sheet(isPresented: self.$showingAddGroupSheet) {
                AddGroupSheet(targetGroupID: self.targetGroupID)
            }
            .alert(
                String(localized: "Cannot Add Project", comment: "Add project error alert title"),
                isPresented: self.$showingProjectError
            ) {
                Button(String(localized: "OK", comment: "OK button"), role: .cancel) {}
                    .accessibilityIdentifier("ProjectSidebar.projectErrorOKButton")
            } message: {
                Text(self.projectErrorMessage)
            }
            .alert(
                String(localized: "Failed to Load Sidebar", comment: "Sidebar load error alert title"),
                isPresented: self.$showingLoadError
            ) {
                Button(String(localized: "OK", comment: "OK button"), role: .cancel) {}
                    .accessibilityIdentifier("ProjectSidebar.loadErrorOKButton")
            } message: {
                Text(String(
                    localized: "The sidebar data could not be read. Your projects are safe, but you may need to re-add them.",
                    comment: "Sidebar load error alert message"
                ))
            }
            .onAppear {
                if self.windowState.services.projects.loadError != nil {
                    self.showingLoadError = true
                }
            }
            .onChange(of: self.windowState.selectedProjectID) { oldValue, newValue in
                DZLog("ProjectSidebar onChange: \(String(describing: oldValue)) -> \(String(describing: newValue))")
                self.handleProjectSelectionChange(from: oldValue, to: newValue)
            }
            .unsavedChangesAlert(isPresented: self.$showingUnsavedAlert) { action in
                switch action {
                case .save:
                    self.windowState.saveBodyChanges()
                    // Still unsaved if writing the file failed
                    if self.windowState.hasUnsavedBodyChanges {
                        self.revertProjectSelection()
                    } else {
                        self.commitPendingProjectSelection()
                    }
                case .discard:
                    self.windowState.discardBodyChanges()
                    self.commitPendingProjectSelection()
                case .cancel:
                    self.revertProjectSelection()
                }
            }
    }

    private func handleProjectSelectionChange(from oldID: UUID?, to newID: UUID?) {
        // If selecting the same project, do nothing
        if newID == oldID {
            return
        }

        // If we're in the middle of handling unsaved changes, ignore further changes
        if self.pendingProjectID != nil {
            return
        }

        // If there are unsaved changes, show dialog
        if self.windowState.hasUnsavedBodyChanges {
            self.pendingProjectID = newID
            // Revert selection immediately to prevent project loading
            self.windowState.selectedProjectID = oldID
            self.showingUnsavedAlert = true
        } else {
            // No unsaved changes, proceed with project change
            self.windowState.handleProjectSelectionChange()
        }
    }

    private func commitPendingProjectSelection() {
        guard let pendingID = self.pendingProjectID else { return }
        // Clear first to allow onChange to proceed normally
        self.pendingProjectID = nil
        self.windowState.clearBodyEditing()
        self.windowState.selectedProjectID = pendingID
    }

    private func revertProjectSelection() {
        // Selection was already reverted, just clear pending
        self.pendingProjectID = nil
        self.windowState.cancelPendingNavigation()
    }

    private func handleAddProjectResult(_ result: Result<URL, Error>) {
        switch result {
        case let .success(url):
            do {
                let project = try self.windowState.services.projects.validateAndAddProject(
                    from: url,
                    toGroupWithID: self.targetGroupID
                )
                self.windowState.selectProject(project)
            } catch {
                self.projectErrorMessage = error.localizedDescription
                self.showingProjectError = true
            }

        case let .failure(error):
            // User cancelled or error - ignore cancellation
            if (error as NSError).code != NSUserCancelledError {
                self.projectErrorMessage = error.localizedDescription
                self.showingProjectError = true
            }
        }
    }

    @ViewBuilder
    private var sidebarContent: some View {
        if self.showSearchResults {
            GlobalSearchResultsList()
        } else {
            @Bindable var windowState = self.windowState
            SidebarOutlineView(
                projects: self.windowState.services.projects,
                selectedProjectID: $windowState.selectedProjectID,
                onAddProject: { groupID in
                    self.targetGroupID = groupID
                    self.showingAddProjectPicker = true
                },
                onAddGroup: { groupID in
                    self.targetGroupID = groupID
                    self.showingAddGroupSheet = true
                },
                onProjectAddError: { error in
                    self.projectErrorMessage = error.localizedDescription
                    self.showingProjectError = true
                }
            )
            .safeAreaInset(edge: .bottom) {
                self.bottomBar
            }
        }
    }

    private var bottomBar: some View {
        HStack {
            Menu {
                Button {
                    self.targetGroupID = nil
                    self.showingAddProjectPicker = true
                } label: {
                    SwiftUI.Label(
                        String(localized: "Add Project...", comment: "Menu item to add project"),
                        systemImage: "folder.badge.plus"
                    )
                }
                .accessibilityIdentifier("ProjectSidebar.addProjectButton")

                Button {
                    self.targetGroupID = nil
                    self.showingAddGroupSheet = true
                } label: {
                    SwiftUI.Label(
                        String(localized: "Add Group...", comment: "Menu item to add group"),
                        systemImage: "folder.badge.gearshape"
                    )
                }
                .accessibilityIdentifier("ProjectSidebar.addGroupButton")
            } label: {
                Image(systemName: "plus.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .padding(8)
            .accessibilityLabel(Text(
                "Add project or group",
                tableName: "Accessibility",
                bundle: .main,
                comment: "Accessibility label for the sidebar menu that adds a project or a group"
            ))
            .accessibilityIdentifier("ProjectSidebar.addMenu")
            Spacer()
        }
    }
}

#Preview {
    ProjectSidebar()
        .environment(WindowState(services: AppServices()))
}
