//
//  FileWriter.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import Foundation

/// Writes body content directly to markdown files (preserves frontmatter)
struct FileWriter {
    struct Error: LocalizedError {
        let message: String
        var errorDescription: String? {
            self.message
        }
    }

    private let parser = Parser()

    /// Update the body of an item file, preserving frontmatter. Recreates the file if it was deleted externally.
    /// - Returns: The path written to, which differs from the item's if the file was moved externally
    func updateBody(of item: Item, newBody: String, in project: Project) throws -> URL {
        let path = self.currentPath(of: item, in: project)
        let frontmatter: String

        if let path {
            let content = try String(contentsOf: path, encoding: .utf8)
            guard let parts = self.parser.splitFrontmatter(from: content) else {
                throw Error(message: "Invalid frontmatter in \(path.lastPathComponent)")
            }
            frontmatter = parts.frontmatter
        } else {
            frontmatter = item.frontmatter
            try FileManager.default.createDirectory(
                at: item.filePath.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
        }

        let targetPath = path ?? item.filePath
        try "\(frontmatter)\n\n\(newBody)\n".write(to: targetPath, atomically: true, encoding: .utf8)
        return targetPath
    }

    /// Closing, reopening, renaming and changing the category move the file, which the watcher reports with a delay
    private func currentPath(of item: Item, in project: Project) -> URL? {
        if FileManager.default.fileExists(atPath: item.filePath.path) {
            return item.filePath
        }

        let files = FileManager.default.enumerator(at: project.stackURL, includingPropertiesForKeys: nil)
        return files?.lazy.compactMap { $0 as? URL }.first {
            $0.pathExtension == CLIConstants.FileConventions.markdownExtension && $0.lastPathComponent
                .hasPrefix(item.id)
        }
    }
}
