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

    @State private var isShowingEditSheet = false
    @State private var isShowingUnsavedAlert = false
    @State private var pendingItemID: String?
    @State private var isProcessing = false

    var body: some View {
        SwiftUI.Group {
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
        .unsavedChangesAlert(isPresented: self.$isShowingUnsavedAlert) { action in
            switch action {
            case .save:
                if self.windowState.saveBodyChanges() {
                    self.commitPendingSelection()
                } else {
                    self.revertSelection()
                }
            case .discard:
                self.windowState.discardBodyChanges()
                self.commitPendingSelection()
            case .cancel:
                self.revertSelection()
            }
        }
    }

    // MARK: Private

    private var displayedItem: Item? {
        // If we're editing an item and there are unsaved changes, show that item, even if its file is gone
        if self.windowState.hasUnsavedBodyChanges || self.windowState.isEditingRemovedItem {
            return self.windowState.currentEditingItem
        }
        return self.windowState.selectedItem
    }

    private func handleSelectionChange(from _: String?, to newID: String?) {
        if newID == self.windowState.editingBodyItemID {
            return
        }

        if self.windowState.hasUnsavedBodyChanges {
            self.pendingItemID = newID
            self.isShowingUnsavedAlert = true
        } else if let newID, let item = self.windowState.currentProjectState?.item(withID: newID) {
            self.windowState.startEditingBody(for: item)
        } else {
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
        self.windowState.selectedItemID = self.windowState.editingBodyItemID
        self.pendingItemID = nil
    }

    private func detailContent(_ item: Item) -> some View {
        VStack(spacing: 0) {
            self.headerSection(item)

            Divider()

            VSplitView {
                ItemBody(isEditable: !item.isRemote)
                    .padding()

                VStack(spacing: 0) {
                    Divider()

                    AttachmentSection(item: item)
                        .padding()
                }
                .frame(minHeight: 80)
            }
        }
        .sheet(isPresented: self.$isShowingEditSheet) {
            EditItemSheet(item: item)
        }
    }

    private func headerSection(_ item: Item) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Text(item.title)
                    .font(.title2)
                    .fontWeight(.semibold)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("ItemDetailView.titleLabel")

                Spacer()

                self.actionButton(item)
            }

            HStack {
                HStack(spacing: 4) {
                    Text(String(localized: "ID:", comment: "Item ID label"))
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

            HStack(spacing: 4) {
                Text(String(localized: "Author:", comment: "Author label"))
                    .foregroundStyle(.secondary)
                Text(item.author)
                    .accessibilityIdentifier("ItemDetailView.authorLabel")
            }
            .font(.caption)

            self.remoteNote(item)
        }
        .padding()
        .background(.bar)
    }

    @ViewBuilder
    private func remoteNote(_ item: Item) -> some View {
        if let status = self.windowState.currentProjectState?.remoteStatus(of: item) {
            SwiftUI.Label(self.remoteNoteText(status), systemImage: status.imageName)
                .font(.callout)
                .accessibilityIdentifier(
                    status == .remoteOnly ? "ItemDetailView.remoteLabel" : "ItemDetailView.closedOnRemoteLabel"
                )
        }
    }

    private func remoteNoteText(_ status: RemoteStatus) -> String {
        switch status {
        case .remoteOnly:
            String(
                localized: "This item is only on the git remote. Pull it to make changes.",
                comment: "Note in the detail view of an item that can't be changed"
            )
        case .closedOnRemote:
            String(
                localized: "This item was closed on the git remote.",
                comment: "Note in the detail view of an item that is still open locally"
            )
        }
    }

    @ViewBuilder
    private func actionButton(_ item: Item) -> some View {
        if item.isTemplate || item.isRemote {
            EmptyView()
        } else if item.status == .open {
            Button {
                self.perform { await self.windowState.close(item) }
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
                self.perform { await self.windowState.reopen(item) }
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

    private func perform(_ operation: @escaping () async -> Void) {
        self.isProcessing = true
        Task {
            await operation()
            self.isProcessing = false
        }
    }
}

#Preview {
    ItemDetailView()
        .environment(WindowState(services: AppServices()))
}
