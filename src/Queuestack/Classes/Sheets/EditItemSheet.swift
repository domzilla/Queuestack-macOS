//
//  EditItemSheet.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import DZFoundation
import SwiftUI

struct EditItemSheet: View {
    @Environment(WindowState.self) private var windowState
    @Environment(\.dismiss) private var dismiss

    let item: Item

    @State private var title: String
    @State private var selectedLabels: Set<String>
    @State private var selectedCategory: String?
    @State private var newLabelText = ""
    @State private var newCategoryText = ""
    @State private var isSaving = false
    @State private var errorMessage: String?

    init(item: Item) {
        self.item = item
        self._title = State(initialValue: item.title)
        self._selectedLabels = State(initialValue: Set(item.labels))
        self._selectedCategory = State(initialValue: item.category)
    }

    var body: some View {
        VStack(spacing: 16) {
            Text(String(localized: "Edit Item", comment: "Edit item sheet title"))
                .font(.headline)

            // Title field
            VStack(alignment: .leading, spacing: 4) {
                Text(String(localized: "Title", comment: "Title field label"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField(
                    String(localized: "Enter title...", comment: "Title placeholder"),
                    text: self.$title
                )
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel(Text(
                    "Title",
                    tableName: "Accessibility",
                    bundle: .main,
                    comment: "Accessibility label for the field that holds the item title"
                ))
                .accessibilityIdentifier("EditItemSheet.titleField")
            }

            // Labels section
            VStack(alignment: .leading, spacing: 8) {
                Text(String(localized: "Labels", comment: "Labels section header"))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                LabelPicker(
                    labels: self.windowState.currentProjectState?.labels ?? [],
                    selectedLabels: self.$selectedLabels,
                    newLabelText: self.$newLabelText
                )
            }

            // Category section (only for non-templates)
            if !self.item.isTemplate {
                VStack(alignment: .leading, spacing: 8) {
                    Text(String(localized: "Category", comment: "Category section header"))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    CategoryPicker(
                        categories: self.windowState.currentProjectState?.categories ?? [],
                        selectedCategory: self.$selectedCategory,
                        newCategoryText: self.$newCategoryText
                    )
                }
            }

            if let errorMessage = self.errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
                    .font(.caption)
                    .accessibilityIdentifier("EditItemSheet.errorLabel")
            }

            HStack {
                Button(String(localized: "Cancel", comment: "Cancel button")) {
                    self.dismiss()
                }
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel(Text(
                    "Cancel",
                    tableName: "Accessibility",
                    bundle: .main,
                    comment: "Accessibility label for the Cancel button"
                ))
                .accessibilityIdentifier("EditItemSheet.cancelButton")

                Spacer()

                Button(String(localized: "Save", comment: "Save button")) {
                    self.saveChanges()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(self.title.trimmingCharacters(in: .whitespaces).isEmpty || self.isSaving)
                .accessibilityLabel(Text(
                    "Save",
                    tableName: "Accessibility",
                    bundle: .main,
                    comment: "Accessibility label for the button that saves the item changes"
                ))
                .accessibilityIdentifier("EditItemSheet.saveButton")
            }
        }
        .padding()
        .frame(width: 400)
    }

    private func saveChanges() {
        guard let projectState = self.windowState.currentProjectState else { return }

        self.isSaving = true
        self.errorMessage = nil

        Task {
            do {
                try await projectState.update(
                    self.item,
                    title: self.title.trimmingCharacters(in: .whitespaces),
                    labels: LabelPicker.labels(byAdding: self.newLabelText, to: self.selectedLabels),
                    category: CategoryPicker.category(
                        selected: self.selectedCategory,
                        newCategoryText: self.newCategoryText
                    )
                )
                self.dismiss()
            } catch {
                self.errorMessage = error.localizedDescription
                DZErrorLog(error)
            }
            self.isSaving = false
        }
    }
}

#Preview {
    EditItemSheet(item: Item.placeholder())
        .environment(WindowState(services: AppServices()))
}
