//
//  ItemFilter.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import Foundation

struct ItemFilter: Equatable {
    var mode: FilterMode = .open
    var searchQuery = ""
    var category: String?
    var labels: Set<String> = []

    enum FilterMode: String, CaseIterable {
        case open
        case closed
        case templates
    }

    // MARK: Accessors

    /// Templates have no category
    var activeCategory: String? {
        self.mode == .templates ? nil : self.category
    }

    /// Whether anything besides the mode limits the items
    var isFiltering: Bool {
        !self.searchQuery.isEmpty || self.activeCategory != nil || !self.labels.isEmpty
    }

    // MARK: Public

    /// The mode isn't checked, it determines which items to filter in the first place
    func matches(_ item: Item) -> Bool {
        if let category = self.activeCategory, item.category != category {
            return false
        }

        // Any of them is enough, as with the CLI's label filter
        if !self.labels.isEmpty, self.labels.isDisjoint(with: item.labels) {
            return false
        }

        guard !self.searchQuery.isEmpty else { return true }
        return ([item.title, item.id] + item.labels + [item.category].compactMap(\.self))
            .contains { $0.localizedCaseInsensitiveContains(self.searchQuery) }
    }
}
