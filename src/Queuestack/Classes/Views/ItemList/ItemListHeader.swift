//
//  ItemListHeader.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import SwiftUI

struct ItemListHeader: View {
    @Environment(WindowState.self) private var windowState

    var body: some View {
        @Bindable var windowState = self.windowState

        VStack(alignment: .leading, spacing: 8) {
            // Row 1: Local search field
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField(
                    String(localized: "Search locally...", comment: "Local search placeholder"),
                    text: $windowState.filter.searchQuery
                )
                .textFieldStyle(.plain)
                .accessibilityLabel(Text(
                    "Search items",
                    tableName: "Accessibility",
                    bundle: .main,
                    comment: "Accessibility label for the field that searches items in the selected project"
                ))
                .accessibilityIdentifier("ItemListHeader.searchField")

                if !self.windowState.filter.searchQuery.isEmpty {
                    Button {
                        self.windowState.filter.searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(
                        "Clear search",
                        tableName: "Accessibility",
                        bundle: .main,
                        comment: "Accessibility label for the button that clears the search field"
                    ))
                    .accessibilityIdentifier("ItemListHeader.clearSearchButton")
                }
            }
            .padding(6)
            .background(.quaternary)
            .clipShape(RoundedRectangle(cornerRadius: 6))

            // Row 2: Filter picker (left) + Category picker (right)
            HStack {
                self.filterPicker
                Spacer()
                self.categoryPicker
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
        .disabled(self.windowState.selectedProject == nil)
    }

    private var filterPicker: some View {
        @Bindable var windowState = self.windowState

        return Picker("", selection: $windowState.filter.mode) {
            Text(String(localized: "Open", comment: "Open filter option"))
                .tag(ItemFilter.FilterMode.open)
            Text(String(localized: "Closed", comment: "Closed filter option"))
                .tag(ItemFilter.FilterMode.closed)
            Text(String(localized: "Templates", comment: "Templates filter option"))
                .tag(ItemFilter.FilterMode.templates)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .accessibilityLabel(Text(
            "Item filter",
            tableName: "Accessibility",
            bundle: .main,
            comment: "Accessibility label for the picker that switches between open, closed and template items"
        ))
        .accessibilityIdentifier("ItemListHeader.filterPicker")
    }

    private var categoryPicker: some View {
        let categories = self.windowState.currentProjectState?.categories ?? []
        let isFiltering = self.windowState.filter.category != nil

        return Menu {
            Button(String(localized: "All Categories", comment: "All categories filter option")) {
                self.windowState.filter.category = nil
            }
            .accessibilityIdentifier("ItemListHeader.allCategoriesButton")
            Divider()
            ForEach(categories, id: \.self) { category in
                Button(category) {
                    self.windowState.filter.category = category
                }
                .accessibilityIdentifier("ItemListHeader.categoryOptionButton")
            }
        } label: {
            Image(systemName: "line.3.horizontal.decrease.circle\(isFiltering ? ".fill" : "")")
                .foregroundStyle(isFiltering ? Color.accentColor : .secondary)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .accessibilityLabel(Text(
            "Category filter",
            tableName: "Accessibility",
            bundle: .main,
            comment: "Accessibility label for the menu that filters the item list by category"
        ))
        .accessibilityValue(
            self.windowState.filter.category
                ?? String(localized: "All Categories", comment: "All categories filter option")
        )
        .accessibilityIdentifier("ItemListHeader.categoryPicker")
    }
}

#Preview {
    ItemListHeader()
        .environment(WindowState(services: AppServices()))
}
