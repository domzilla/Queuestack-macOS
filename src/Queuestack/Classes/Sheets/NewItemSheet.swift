//
//  NewItemSheet.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import DZFoundation
import SwiftUI

struct NewItemSheet: View {
    @Environment(WindowState.self) private var windowState
    @Environment(\.dismiss) private var dismiss

    let isTemplate: Bool

    @State private var title = ""
    @State private var selectedLabels: Set<String> = []
    @State private var selectedCategory: String?
    @State private var newCategoryText = ""
    @State private var newLabelText = ""
    @State private var isCreating = false
    @State private var errorMessage: String?

    @FocusState private var isTitleFocused: Bool

    var body: some View {
        VStack(spacing: 16) {
            Text(self.sheetTitle)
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
                .focused(self.$isTitleFocused)
                .accessibilityLabel(Text(
                    "Title",
                    tableName: "Accessibility",
                    bundle: .main,
                    comment: "Accessibility label for the field that holds the item title"
                ))
                .accessibilityIdentifier("NewItemSheet.titleField")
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
            if !self.isTemplate {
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
                    .accessibilityIdentifier("NewItemSheet.errorLabel")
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
                .accessibilityIdentifier("NewItemSheet.cancelButton")

                Spacer()

                Button(String(localized: "Create", comment: "Create button")) {
                    self.createItem()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(self.title.trimmingCharacters(in: .whitespaces).isEmpty || self.isCreating)
                .accessibilityLabel(Text(
                    "Create",
                    tableName: "Accessibility",
                    bundle: .main,
                    comment: "Accessibility label for the button that creates the item or group"
                ))
                .accessibilityIdentifier("NewItemSheet.createButton")
            }
        }
        .padding()
        .frame(width: 400)
        .onAppear {
            self.isTitleFocused = true
        }
    }

    private var sheetTitle: String {
        if self.isTemplate {
            return String(localized: "New Template", comment: "New template sheet title")
        }
        return String(localized: "New Item", comment: "New item sheet title")
    }

    private func createItem() {
        let itemTitle = self.title.trimmingCharacters(in: .whitespaces)
        guard !itemTitle.isEmpty else { return }

        self.isCreating = true
        self.errorMessage = nil

        Task {
            do {
                try await self.windowState.createItem(
                    title: itemTitle,
                    labels: LabelPicker.labels(byAdding: self.newLabelText, to: self.selectedLabels).sorted(),
                    category: CategoryPicker.category(
                        selected: self.selectedCategory,
                        newCategoryText: self.newCategoryText
                    ),
                    asTemplate: self.isTemplate
                )
                self.dismiss()
            } catch {
                self.errorMessage = error.localizedDescription
                DZErrorLog(error)
            }
            self.isCreating = false
        }
    }
}

#Preview {
    NewItemSheet(isTemplate: false)
        .environment(WindowState(services: AppServices()))
}
