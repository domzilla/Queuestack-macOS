//
//  ItemDetailView.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import DZFoundation
import SwiftUI

struct ItemDetailView: View {
    @Environment(WindowState.self) private var windowState

    @State private var showingEditSheet = false
    @State private var showingUnsavedAlert = false
    @State private var pendingItemID: String?
    @State private var isProcessing = false

    /// The item to display - either the editing item or selected item
    private var displayedItem: Item? {
        // If we're editing an item and there are unsaved changes, show that item
        if
            let editingID = self.windowState.editingBodyItemID,
            self.windowState.hasUnsavedBodyChanges,
            let item = self.windowState.currentProjectState?.item(withID: editingID)
        {
            return item
        }
        // Otherwise show the selected item
        return self.windowState.selectedItem
    }

    var body: some View {
        // Not a Group: swapping its content while an item's file is being moved would dismiss the unsaved changes alert
        ZStack {
            if let item = self.displayedItem {
                self.detailContent(item)
            } else {
                Color.clear
            }
        }
        .onChange(of: self.windowState.selectedItemID) { oldID, newID in
            self.handleSelectionChange(from: oldID, to: newID)
        }
        .onChange(of: self.windowState.selectedItem) { _, _ in
            self.windowState.handleSelectedItemChange()
        }
        .onChange(of: self.windowState.selectedItem?.body) { _, _ in
            // Sync editing state when item body changes externally (e.g., from another window)
            if let item = self.windowState.selectedItem {
                self.windowState.syncBodyWithItem(item)
            }
        }
        .unsavedChangesAlert(isPresented: self.$showingUnsavedAlert) { action in
            switch action {
            case .save:
                self.windowState.saveBodyChanges()
                self.commitPendingSelection()
            case .discard:
                self.windowState.discardBodyChanges()
                self.commitPendingSelection()
            case .cancel:
                self.revertSelection()
            }
        }
    }

    private func handleSelectionChange(from _: String?, to newID: String?) {
        // If selecting the same item we're already editing, do nothing
        if newID == self.windowState.editingBodyItemID {
            return
        }

        // If there are unsaved changes and we're switching to a different item
        if self.windowState.hasUnsavedBodyChanges {
            self.pendingItemID = newID
            self.showingUnsavedAlert = true
        } else if let newID, let item = self.windowState.currentProjectState?.item(withID: newID) {
            // No unsaved changes, just start editing the new item
            self.windowState.startEditingBody(for: item)
        } else {
            // Selection cleared
            self.windowState.clearBodyEditing()
        }
    }

    private func commitPendingSelection() {
        if
            let pendingID = self.pendingItemID,
            let item = self.windowState.currentProjectState?.item(withID: pendingID)
        {
            self.windowState.startEditingBody(for: item)
        } else {
            self.windowState.clearBodyEditing()
        }
        self.pendingItemID = nil
    }

    private func revertSelection() {
        // Revert selection back to the item we were editing
        self.windowState.selectedItemID = self.windowState.editingBodyItemID
        self.pendingItemID = nil
    }

    private func detailContent(_ item: Item) -> some View {
        VStack(spacing: 0) {
            // Fixed header
            self.headerSection(item)

            Divider()

            // Resizable split between body and attachments
            VSplitView {
                // Body section (TextEditor is already scrollable)
                ItemBody()
                    .padding()

                // Attachments section
                VStack(spacing: 0) {
                    Divider()

                    AttachmentSection(item: item)
                        .padding()
                }
                .frame(minHeight: 80)
            }
        }
        .sheet(isPresented: self.$showingEditSheet) {
            EditItemSheet(item: item)
        }
    }

    private func headerSection(_ item: Item) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // Title row with Close button
            HStack(alignment: .top) {
                Text(item.title)
                    .font(.title2)
                    .fontWeight(.semibold)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("ItemDetailView.titleLabel")

                Spacer()

                self.actionButton(item)
            }

            // Id and Created at row
            HStack {
                HStack(spacing: 4) {
                    Text(String(localized: "Id:", comment: "Item ID label"))
                        .foregroundStyle(.secondary)
                    Text(item.id)
                        .textSelection(.enabled)
                        .accessibilityIdentifier("ItemDetailView.idLabel")
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(item.id, forType: .string)
                    } label: {
                        Image(systemName: "doc.on.doc")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help(String(localized: "Copy ID to clipboard", comment: "Copy ID button tooltip"))
                    .accessibilityLabel(Text(
                        "Copy ID",
                        tableName: "Accessibility",
                        bundle: .main,
                        comment: "Accessibility label for the button that copies the item ID to the clipboard"
                    ))
                    .accessibilityIdentifier("ItemDetailView.copyIDButton")
                }
                .font(.caption)

                Spacer()

                HStack(spacing: 4) {
                    Text(String(localized: "Created at:", comment: "Created date label"))
                        .foregroundStyle(.secondary)
                    Text(item.createdAt, format: Date.FormatStyle(date: .long, time: .shortened))
                        .accessibilityIdentifier("ItemDetailView.createdAtLabel")
                }
                .font(.caption)
            }

            // Author row
            HStack(spacing: 4) {
                Text(String(localized: "Author:", comment: "Author label"))
                    .foregroundStyle(.secondary)
                Text(item.author)
                    .accessibilityIdentifier("ItemDetailView.authorLabel")
            }
            .font(.caption)
        }
        .padding()
        .background(.bar)
    }

    @ViewBuilder
    private func actionButton(_ item: Item) -> some View {
        if item.status == .open {
            Button {
                self.closeItem()
            } label: {
                Text(String(localized: "Close", comment: "Close item button"))
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .disabled(self.isProcessing)
            .accessibilityLabel(Text(
                "Close item",
                tableName: "Accessibility",
                bundle: .main,
                comment: "Accessibility label for the button that closes the displayed item"
            ))
            .accessibilityIdentifier("ItemDetailView.closeItemButton")
        } else {
            Button {
                self.reopenItem()
            } label: {
                Text(String(localized: "Reopen", comment: "Reopen item button"))
            }
            .buttonStyle(.borderedProminent)
            .disabled(self.isProcessing)
            .accessibilityLabel(Text(
                "Reopen item",
                tableName: "Accessibility",
                bundle: .main,
                comment: "Accessibility label for the button that reopens the displayed item"
            ))
            .accessibilityIdentifier("ItemDetailView.reopenItemButton")
        }
    }

    private func closeItem() {
        self.isProcessing = true
        Task {
            do {
                try await self.windowState.closeSelectedItem()
            } catch {
                DZErrorLog(error)
            }
            self.isProcessing = false
        }
    }

    private func reopenItem() {
        self.isProcessing = true
        Task {
            do {
                try await self.windowState.reopenSelectedItem()
            } catch {
                DZErrorLog(error)
            }
            self.isProcessing = false
        }
    }
}

#Preview {
    ItemDetailView()
        .environment(WindowState(services: AppServices()))
}
