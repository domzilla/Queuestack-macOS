//
//  ItemTable.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import DZFoundation
import SwiftUI

struct ItemTable: View {
    @Environment(WindowState.self) private var windowState

    @State private var itemToEdit: Item?
    @State private var itemToDelete: Item?

    var body: some View {
        @Bindable var windowState = self.windowState

        List(self.windowState.filteredItems, selection: $windowState.selectedItemID) { item in
            ItemRow(item: item)
                // The list caches row heights, which depend on the labels
                .id("\(item.id)-\(item.labels.joined(separator: ","))")
        }
        .listStyle(.inset)
        .alternatingRowBackgrounds(.disabled)
        .accessibilityLabel(Text(
            "Items",
            tableName: "Accessibility",
            bundle: .main,
            comment: "Accessibility label for the list of items in the selected project"
        ))
        .accessibilityIdentifier("ItemTable.itemList")
        .contextMenu(forSelectionType: String.self) { selectedIDs in
            if
                let itemID = selectedIDs.first,
                let item = self.windowState.currentProjectState?.item(withID: itemID),
                !item.isRemote
            {
                self.itemContextMenu(item)
            }
        }
        .sheet(item: self.$itemToEdit) { item in
            EditItemSheet(item: item)
        }
        .confirmationDialog(
            String(localized: "Delete Item", comment: "Delete confirmation title"),
            isPresented: Binding(
                get: { self.itemToDelete != nil },
                set: {
                    if !$0 {
                        self.itemToDelete = nil
                    }
                }
            ),
            titleVisibility: .visible
        ) {
            self.deleteDialogButtons
        } message: {
            Text(String(
                localized: "The item and its attachments will be moved to the Trash.",
                comment: "Delete confirmation message"
            ))
        }
    }

    // MARK: Private

    @ViewBuilder
    private func itemContextMenu(_ item: Item) -> some View {
        if item.status == .open || item.isTemplate {
            Button {
                self.itemToEdit = item
            } label: {
                SwiftUI.Label(
                    String(localized: "Edit…", comment: "Context menu edit item"),
                    systemImage: "pencil"
                )
            }
            .accessibilityIdentifier("ItemTable.editItemButton")
        }

        if item.isTemplate {
            EmptyView()
        } else if item.status == .open {
            Button {
                Task {
                    await self.windowState.close(item)
                }
            } label: {
                SwiftUI.Label(
                    String(localized: "Close Item", comment: "Context menu close item"),
                    systemImage: "archivebox"
                )
            }
            .accessibilityIdentifier("ItemTable.closeItemButton")
        } else if item.status == .closed {
            Button {
                Task {
                    await self.windowState.reopen(item)
                }
            } label: {
                SwiftUI.Label(
                    String(localized: "Reopen Item", comment: "Context menu reopen item"),
                    systemImage: "arrow.uturn.backward"
                )
            }
            .accessibilityIdentifier("ItemTable.reopenItemButton")
        }

        Divider()

        Button {
            NSWorkspace.shared.selectFile(
                item.filePath.path,
                inFileViewerRootedAtPath: item.filePath.deletingLastPathComponent().path
            )
        } label: {
            SwiftUI.Label(
                String(localized: "Show in Finder", comment: "Context menu show in Finder"),
                systemImage: "folder"
            )
        }
        .accessibilityIdentifier("ItemTable.showInFinderButton")

        Divider()

        Button(role: .destructive) {
            self.itemToDelete = item
        } label: {
            SwiftUI.Label(
                String(localized: "Delete…", comment: "Context menu delete item"),
                systemImage: "trash"
            )
        }
        .accessibilityIdentifier("ItemTable.deleteItemButton")
    }

    @ViewBuilder
    private var deleteDialogButtons: some View {
        Button(String(localized: "Delete", comment: "Delete button"), role: .destructive) {
            if let item = self.itemToDelete {
                self.windowState.delete(item)
            }
        }
        .accessibilityIdentifier("ItemTable.confirmDeleteButton")
        Button(String(localized: "Cancel", comment: "Cancel button"), role: .cancel) {
            self.itemToDelete = nil
        }
        .accessibilityIdentifier("ItemTable.cancelDeleteButton")
    }
}

#Preview {
    ItemTable()
        .environment(WindowState(services: AppServices()))
}
