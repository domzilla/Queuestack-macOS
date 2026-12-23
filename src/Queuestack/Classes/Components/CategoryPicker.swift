//
//  CategoryPicker.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 04/02/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import SwiftUI

struct CategoryPicker: View {
    @Binding var selectedCategory: String?
    @Binding var newCategoryText: String

    let categories: [String]

    var body: some View {
        self.categoryOption(nil)

        ForEach(self.categories, id: \.self) { category in
            self.categoryOption(category)
        }

        TextField(
            String(localized: "New category…", comment: "New category placeholder"),
            text: self.$newCategoryText
        )
        .textFieldStyle(.roundedBorder)
        .accessibilityLabel(Text(
            "New category",
            tableName: "Accessibility",
            bundle: .main,
            comment: "Accessibility label for the field that names a new category"
        ))
        .accessibilityIdentifier("CategoryPicker.newCategoryField")
    }

    // MARK: Public

    /// The typed category takes effect without being added explicitly
    static func category(selected: String?, newCategoryText: String) -> String? {
        let newCategory = newCategoryText.trimmingCharacters(in: .whitespaces)
        return newCategory.isEmpty ? selected : newCategory
    }

    // MARK: Private

    @ViewBuilder
    private func categoryOption(_ category: String?) -> some View {
        let isSelected = self.selectedCategory == category && self.newCategoryText.isEmpty
        let displayLabel = category ?? String(localized: "None", comment: "No category option")

        Button {
            self.selectedCategory = category
            self.newCategoryText = ""
        } label: {
            HStack {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                    .accessibilityHidden(true)
                Text(displayLabel)
                    .foregroundStyle(category == nil ? Color.secondary : Color.primary)
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("CategoryPicker.categoryOptionButton")
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 8) {
        CategoryPicker(
            selectedCategory: .constant("Bug"),
            newCategoryText: .constant(""),
            categories: ["Bug", "Feature", "Enhancement"]
        )
    }
    .padding()
    .frame(width: 300)
}
