//
//  FileReader.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import DZFoundation
import Foundation

nonisolated struct FileReader {
    private let parser = Parser()

    // MARK: Public

    func readItem(at path: URL, project: Project, isRemote: Bool = false) throws -> Item {
        let content = try String(contentsOf: path, encoding: .utf8)
        let parsed = try self.parser.parseMarkdownFile(content: content, filePath: path)
        let root = isRemote ? project.mirror(containing: path) : project

        return Item(
            id: parsed.id,
            title: parsed.title,
            author: parsed.author,
            createdAt: parsed.createdAt,
            status: parsed.status,
            labels: parsed.labels,
            attachments: parsed.attachments,
            category: root.flatMap { self.parser.extractCategory(from: path, project: $0) },
            body: parsed.body,
            filePath: path,
            isTemplate: root.map { path.path.hasPrefix($0.templateURL.path + "/") } ?? false,
            isRemote: isRemote,
            frontmatter: parsed.frontmatter
        )
    }

    /// Skips files that can't be read, e.g. because they were moved since the CLI listed them. Not on the main thread,
    /// as there can be hundreds of them.
    @concurrent
    func readItems(at paths: [URL], project: Project, isRemote: Bool) async -> [Item] {
        paths.compactMap { path in
            do {
                return try self.readItem(at: path, project: project, isRemote: isRemote)
            } catch {
                DZErrorLog(error)
                return nil
            }
        }
    }
}
