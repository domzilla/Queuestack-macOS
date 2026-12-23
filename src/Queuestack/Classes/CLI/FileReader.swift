//
//  FileReader.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import DZFoundation
import Foundation

struct FileReader {
    private let parser = Parser()

    // MARK: Public

    func readItem(at path: URL, project: Project) throws -> Item {
        let content = try String(contentsOf: path, encoding: .utf8)
        let parsed = try self.parser.parseMarkdownFile(content: content, filePath: path)
        let mirror = project.mirror(containing: path)
        let root = mirror ?? project

        return Item(
            id: parsed.id,
            title: parsed.title,
            author: parsed.author,
            createdAt: parsed.createdAt,
            status: parsed.status,
            labels: parsed.labels,
            attachments: parsed.attachments,
            category: self.parser.extractCategory(from: path, project: root),
            body: parsed.body,
            filePath: path,
            isTemplate: path.path.hasPrefix(root.templateURL.path + "/"),
            isRemote: mirror != nil,
            frontmatter: parsed.frontmatter
        )
    }

    /// Skips files that can't be read, e.g. because they were moved since the CLI listed them
    func readItems(at paths: [URL], project: Project) -> [Item] {
        paths.compactMap { path in
            do {
                return try self.readItem(at: path, project: project)
            } catch {
                DZErrorLog(error)
                return nil
            }
        }
    }
}
