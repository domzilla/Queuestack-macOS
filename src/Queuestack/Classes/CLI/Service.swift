//
//  Service.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import DZFoundation
import Foundation

/// High-level API for queuestack operations
@MainActor
final class Service {
    private let runner: CLIRunner
    private let fileReader = FileReader()
    private let fileWriter = FileWriter()

    private var lastChange: Task<Void, Never>?

    init(binaryPath: String = CLIConstants.defaultBinaryPath) {
        self.runner = CLIRunner(binaryPath: binaryPath)
    }

    // MARK: - Reading

    func readItem(at path: URL, in project: Project) throws -> Item {
        try self.fileReader.readItem(at: path, project: project)
    }

    func loadAllItems(in project: Project) async throws -> [Item] {
        async let openPaths = self.listPaths(flag: CLIConstants.List.Flag.open, in: project)
        async let closedPaths = self.listPaths(flag: CLIConstants.List.Flag.closed, in: project)
        async let templatePaths = self.listPaths(flag: CLIConstants.List.Flag.templates, in: project)

        // Read last and in one go, so that changes made while listing aren't missed
        let paths = try await openPaths + closedPaths + templatePaths
        return self.fileReader.readItems(at: paths, project: project)
    }

    func listTemplates(in project: Project) async throws -> [Item] {
        let paths = try await self.listPaths(flag: CLIConstants.List.Flag.templates, in: project)
        return self.fileReader.readItems(at: paths, project: project)
    }

    func listLabels(in project: Project) async throws -> [String] {
        try await self.listNames(flag: CLIConstants.List.Flag.labels, in: project)
    }

    func listCategories(in project: Project) async throws -> [String] {
        try await self.listNames(flag: CLIConstants.List.Flag.categories, in: project)
    }

    /// Full-text search
    func search(query: String, in project: Project, closed: Bool) async throws -> [Item] {
        var arguments = [
            CLIConstants.Search.command,
            CLIConstants.Search.Flag.noInteractive,
            CLIConstants.Search.Flag.fullText,
        ]
        if closed {
            arguments.append(CLIConstants.Search.Flag.closed)
        }
        arguments += [CLIConstants.endOfOptions, query]

        let result = try await self.runner.run(arguments: arguments, workingDirectory: project.path)
        if result.isNoMatchesResult {
            return []
        }
        if let error = result.error {
            throw error
        }
        return self.fileReader.readItems(at: self.itemPaths(in: result.lines, of: project), project: project)
    }

    // MARK: - Creating

    func createItem(
        title: String,
        labels: [String],
        category: String?,
        asTemplate: Bool,
        in project: Project
    ) async throws
        -> Item
    {
        var arguments = [CLIConstants.New.command, CLIConstants.New.Flag.noInteractive]
        if asTemplate {
            arguments.append(CLIConstants.New.Flag.asTemplate)
        }
        arguments += labels.map { "\(CLIConstants.New.Flag.label)=\($0)" }
        if let category {
            arguments.append("\(CLIConstants.New.Flag.category)=\(category)")
        }
        arguments += [CLIConstants.endOfOptions, title]

        return try await self.runReturningItem(arguments, in: project)
    }

    // MARK: - Updating

    /// Updates everything that differs from the item in a single command, so it can't be applied partially
    func update(
        _ item: Item,
        title: String,
        labels: Set<String>,
        category: String?,
        in project: Project
    ) async throws
        -> Item
    {
        var changes: [String] = []
        if title != item.title {
            changes.append("\(CLIConstants.Update.Flag.title)=\(title)")
        }
        changes += labels.subtracting(item.labels).sorted().map { "\(CLIConstants.Update.Flag.label)=\($0)" }
        changes += Set(item.labels).subtracting(labels).sorted().map {
            "\(CLIConstants.Update.Flag.removeLabel)=\($0)"
        }
        if category != item.category {
            changes.append(
                category.map { "\(CLIConstants.Update.Flag.category)=\($0)" }
                    ?? CLIConstants.Update.Flag.removeCategory
            )
        }
        guard !changes.isEmpty else { return item }

        let lines = try await self.runChange(
            [CLIConstants.Update.command] + self.reference(to: item) + changes,
            in: project
        )
        // There is no path if the values equal the current ones after the CLI normalized them
        let path = self.itemPaths(in: lines, of: project).first ?? item.filePath
        let updatedItem = try self.fileReader.readItem(at: path, project: project)
        try self.moveAttachments(of: item, to: updatedItem)
        return updatedItem
    }

    /// The CLI doesn't rename the attachments directory along with the item
    private func moveAttachments(of item: Item, to updatedItem: Item) throws {
        let source = item.attachmentsDirectoryURL
        let destination = updatedItem.attachmentsDirectoryURL
        guard
            source != destination,
            FileManager.default.fileExists(atPath: source.path),
            !FileManager.default.fileExists(atPath: destination.path) else { return }

        try FileManager.default.moveItem(at: source, to: destination)
    }

    /// Update item body (direct file write, not via CLI)
    func updateBody(of item: Item, to newBody: String, in project: Project) throws -> Item {
        let path = try self.fileWriter.updateBody(of: item, newBody: newBody, in: project)
        return try self.fileReader.readItem(at: path, project: project)
    }

    func close(item: Item, in project: Project) async throws -> Item {
        try await self.runReturningItem(
            [CLIConstants.Close.command] + self.reference(to: item),
            in: project
        )
    }

    func reopen(item: Item, in project: Project) async throws -> Item {
        try await self.runReturningItem(
            [CLIConstants.Reopen.command] + self.reference(to: item),
            in: project
        )
    }

    // MARK: - Attachments

    /// - Parameter attachments: File paths or URLs
    func addAttachments(_ attachments: [String], to item: Item, in project: Project) async throws {
        try await self.runChange(
            [CLIConstants.Attachments.command, CLIConstants.Attachments.Add.subcommand]
                + self.reference(to: item)
                + [CLIConstants.endOfOptions]
                + attachments,
            in: project
        )
    }

    /// - Parameter indices: 0-based
    func removeAttachments(at indices: [Int], from item: Item, in project: Project) async throws {
        try await self.runChange(
            [CLIConstants.Attachments.command, CLIConstants.Attachments.Remove.subcommand]
                + self.reference(to: item)
                + indices.map { String($0 + 1) }, // the CLI counts from 1
            in: project
        )
    }

    // MARK: - Helpers

    /// The CLI doesn't find templates by ID
    private func reference(to item: Item) -> [String] {
        item.isTemplate
            ? [CLIConstants.ItemReference.file, item.filePath.path]
            : [CLIConstants.ItemReference.id, item.id]
    }

    /// Runs changes one after another, as two processes changing the same file would overwrite each other
    @discardableResult
    private func runChange(_ arguments: [String], in project: Project) async throws -> [String] {
        let previousChange = self.lastChange
        let change = Task {
            await previousChange?.value
            return try await self.run(arguments, in: project)
        }
        self.lastChange = Task { _ = try? await change.value }
        return try await change.value
    }

    /// - Returns: The non-empty lines of the output
    private func run(_ arguments: [String], in project: Project) async throws -> [String] {
        let result = try await self.runner.run(arguments: arguments, workingDirectory: project.path)
        if let error = result.error {
            throw error
        }
        return result.lines
    }

    /// Runs a command that prints the path of the item it created or changed
    private func runReturningItem(_ arguments: [String], in project: Project) async throws -> Item {
        let lines = try await self.runChange(arguments, in: project)
        guard let path = self.itemPaths(in: lines, of: project).first else {
            throw CLIRunner.Error(message: String(
                localized: "Unexpected response from the queuestack CLI",
                comment: "Error when the output of the qs command line tool can't be interpreted"
            ))
        }
        return try self.fileReader.readItem(at: path, project: project)
    }

    private func listPaths(flag: String, in project: Project) async throws -> [URL] {
        let lines = try await self.run(
            [CLIConstants.List.command, flag, CLIConstants.List.Flag.noInteractive],
            in: project
        )
        return self.itemPaths(in: lines, of: project)
    }

    private func listNames(flag: String, in project: Project) async throws -> [String] {
        let lines = try await self.run(
            [CLIConstants.List.command, flag, CLIConstants.List.Flag.noInteractive],
            in: project
        )
        return lines.filter { !CLIConstants.List.emptyMessages.contains($0) }
    }

    /// Paths are printed on their own or after a message, like "✓ Updated item: <path>"
    private func itemPaths(in lines: [String], of project: Project) -> [URL] {
        lines
            .filter { $0.hasSuffix(CLIConstants.FileConventions.markdownExtensionWithDot) }
            .map { line in
                let path = line.range(of: ": ", options: .backwards).map { String(line[$0.upperBound...]) } ?? line
                return project.path.appendingPathComponent(path)
            }
    }
}
