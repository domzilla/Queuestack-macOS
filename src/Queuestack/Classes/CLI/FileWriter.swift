//
//  FileWriter.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import Foundation

struct FileWriter {
    private let parser = Parser()

    // MARK: Public

    /// Update the body of an item file, preserving frontmatter. Recreates the file if it was deleted externally.
    /// - Returns: The path written to, which differs from the item's if the file was moved externally
    func updateBody(of item: Item, newBody: String, in project: Project) throws -> URL {
        // Writing atomically would replace the copy even though it's write-protected
        guard !item.isRemote else {
            throw CocoaError(.fileWriteNoPermission, userInfo: [NSFilePathErrorKey: item.filePath.path])
        }

        let path = self.currentPath(of: item, in: project)
        let frontmatter: String

        if let path {
            let content = try String(contentsOf: path, encoding: .utf8)
            guard let parts = self.parser.splitFrontmatter(from: content) else {
                throw Parser.Error.invalidFrontmatter(in: path)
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
    func currentPath(of item: Item, in project: Project) -> URL? {
        if FileManager.default.fileExists(atPath: item.filePath.path) {
            return item.filePath
        }

        let files = FileManager.default.enumerator(at: project.stackURL, includingPropertiesForKeys: nil)
        return files?.lazy.compactMap { $0 as? URL }.first {
            CLIConstants.FileConventions.isItemFile($0.path) && $0.lastPathComponent.hasPrefix(item.id)
        }
    }
}
