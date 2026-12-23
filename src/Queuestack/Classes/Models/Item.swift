//
//  Item.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import Foundation

nonisolated struct Item: Identifiable, Hashable {
    let id: String
    var title: String
    var author: String
    var createdAt: Date
    var status: Status
    var labels: [String]
    var attachments: [String]
    var category: String?
    var body: String
    let filePath: URL
    let isTemplate: Bool

    /// Whether it only exists on the git remote. The file is a read-only copy then.
    var isRemote = false

    /// Raw frontmatter, needed to write the item back after its file was deleted externally
    var frontmatter = ""

    enum Status: String, Codable, Hashable {
        case open
        case closed
    }

    // MARK: Accessors

    /// Templates have the status `open`, but aren't open items
    var mode: ItemFilter.FilterMode {
        switch self.status {
        case _ where self.isTemplate:
            .templates
        case .open:
            .open
        case .closed:
            .closed
        }
    }

    /// Format: `{item-stem}.attachments/` as sibling to the item file
    var attachmentsDirectoryURL: URL {
        let stem = self.filePath.deletingPathExtension().lastPathComponent
        return self.filePath.deletingLastPathComponent()
            .appendingPathComponent(stem + CLIConstants.FileConventions.attachmentDirectorySuffix, isDirectory: true)
    }

    // MARK: Public

    /// Attachments are either file names or URLs
    static func isURL(attachment: String) -> Bool {
        attachment.hasPrefix(CLIConstants.FileConventions.URLScheme.http)
            || attachment.hasPrefix(CLIConstants.FileConventions.URLScheme.https)
    }
}

extension Item {
    static func placeholder(id: String = "000000-XXXXXX", isTemplate: Bool = false) -> Item {
        Item(
            id: id,
            title: "Untitled",
            author: "Unknown",
            createdAt: Date(),
            status: .open,
            labels: [],
            attachments: [],
            category: nil,
            body: "",
            filePath: URL(filePath: "/tmp/placeholder.md"),
            isTemplate: isTemplate
        )
    }
}
