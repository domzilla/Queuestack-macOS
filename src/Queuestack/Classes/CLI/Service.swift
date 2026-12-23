//
//  Service.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import DZFoundation
import Foundation

@MainActor
final class Service {
    private let runner: CLIRunner
    private let fileReader = FileReader()
    private let fileWriter = FileWriter()

    /// The last queued change per project
    private var lastChanges: [Project.ID: Task<Void, Never>] = [:]

    init(binaryPath: String = CLIConstants.defaultBinaryPath) {
        self.runner = CLIRunner(binaryPath: binaryPath)
    }

    // MARK: Public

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

    /// Items that only exist on the git remote, plus the remote versions of open items that were closed there
    func loadRemoteItems(in project: Project, shouldFetch: Bool) async throws -> [Item] {
        // Not at the same time as the others, so that they use what it fetches
        let openPaths = try await self.listRemotePaths(
            flag: CLIConstants.List.Flag.open,
            shouldFetch: shouldFetch,
            in: project
        )
        async let closedPaths = self.listRemotePaths(flag: CLIConstants.List.Flag.closed, in: project)
        async let templatePaths = self.listRemotePaths(flag: CLIConstants.List.Flag.templates, in: project)

        let paths = try await openPaths + closedPaths + templatePaths
        return self.fileReader.readItems(at: paths, project: project)
    }

    func listTemplates(in project: Project) async throws -> [Item] {
        let paths = try await self.listPaths(flag: CLIConstants.List.Flag.templates, in: project)
        return self.fileReader.readItems(at: paths, project: project)
    }

    func listRemoteTemplates(in project: Project) async throws -> [Item] {
        let paths = try await self.listRemotePaths(flag: CLIConstants.List.Flag.templates, in: project)
        return self.fileReader.readItems(at: paths, project: project)
    }

    func listLabels(in project: Project) async throws -> [String] {
        try await self.listNames(flag: CLIConstants.List.Flag.labels, in: project)
    }

    func listCategories(in project: Project) async throws -> [String] {
        try await self.listNames(flag: CLIConstants.List.Flag.categories, in: project)
    }

    func search(query: String, in project: Project, isClosed: Bool) async throws -> [Item] {
        let result = try await self.runner.run(
            arguments: self.searchArguments(query: query, isClosed: isClosed),
            workingDirectory: project.path
        )
        if result.isNoMatchesResult {
            return []
        }
        if let error = result.error {
            throw error
        }
        return self.fileReader.readItems(at: self.itemPaths(in: result.lines, of: project), project: project)
    }

    /// Finds items that only exist on the git remote, as of the last fetch
    func searchRemote(query: String, in project: Project, isClosed: Bool) async throws -> [Item] {
        let paths = try await self.remotePaths(
            arguments: self.searchArguments(query: query, isClosed: isClosed, isRemote: true),
            in: project
        )
        let items = self.fileReader.readItems(at: paths, project: project)
        guard isClosed, !items.isEmpty else { return items }

        // The closed ones include remote versions of items that are still open locally
        let openPaths = try await self.listPaths(flag: CLIConstants.List.Flag.open, in: project)
        let openIDs = Set(self.fileReader.readItems(at: openPaths, project: project).map(\.id))
        return items.filter { !openIDs.contains($0.id) }
    }

    func createItem(
        title: String,
        labels: [String],
        category: String?,
        isTemplate: Bool,
        in project: Project
    ) async throws
        -> Item
    {
        var arguments = [CLIConstants.New.command, CLIConstants.New.Flag.noInteractive]
        if isTemplate {
            arguments.append(CLIConstants.New.Flag.asTemplate)
        }
        arguments += labels.map { "\(CLIConstants.New.Flag.label)=\($0)" }
        if let category {
            arguments.append("\(CLIConstants.New.Flag.category)=\(category)")
        }
        arguments += [CLIConstants.endOfOptions, title]

        return try await self.runReturningItem(arguments, in: project)
    }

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

        return try await self.change(in: project) {
            let lines = try await self.run(
                [CLIConstants.Update.command] + self.reference(to: item, in: project) + changes,
                in: project
            )
            // There is no path if the values equal the current ones after the CLI normalized them
            let path = self.itemPaths(in: lines, of: project).first
                ?? self.fileWriter.currentPath(of: item, in: project)
                ?? item.filePath
            let updatedItem = try self.fileReader.readItem(at: path, project: project)
            try self.moveAttachments(of: item, to: updatedItem)

            // The CLI only finds labels that are written the way it would write them itself
            if let label = Set(item.labels).subtracting(labels).intersection(updatedItem.labels).sorted().first {
                throw CLIRunner.Error(message: String(
                    localized: "The label “\(label)” can only be removed by editing the item’s file.",
                    comment: "Error when the qs command line tool didn't remove a label with an unusual name"
                ))
            }
            return updatedItem
        }
    }

    func updateBody(of item: Item, to newBody: String, in project: Project) throws -> Item {
        let path = try self.fileWriter.updateBody(of: item, newBody: newBody, in: project)
        return try self.fileReader.readItem(at: path, project: project)
    }

    func close(item: Item, in project: Project) async throws -> Item {
        try await self.runReturningItem(
            [CLIConstants.Close.command] + self.reference(to: item, in: project),
            in: project
        )
    }

    func reopen(item: Item, in project: Project) async throws -> Item {
        try await self.runReturningItem(
            [CLIConstants.Reopen.command] + self.reference(to: item, in: project),
            in: project
        )
    }

    /// - Parameter attachments: File paths or URLs
    func addAttachments(_ attachments: [String], to item: Item, in project: Project) async throws {
        _ = try await self.change(in: project) {
            try await self.run(
                [CLIConstants.Attachments.command, CLIConstants.Attachments.Add.subcommand]
                    + self.reference(to: item, in: project)
                    + [CLIConstants.endOfOptions]
                    + attachments,
                in: project
            )
        }
    }

    func removeAttachments(_ attachments: [String], from item: Item, in project: Project) async throws {
        try await self.change(in: project) {
            // The CLI expects positions, which previous changes may have shifted
            let path = self.fileWriter.currentPath(of: item, in: project) ?? item.filePath
            var remaining = try self.fileReader.readItem(at: path, project: project).attachments.map(Optional.some)
            var positions: [String] = []
            for attachment in attachments {
                guard let index = remaining.firstIndex(of: attachment) else { continue }
                remaining[index] = nil
                positions.append(String(index + 1))
            }
            guard !positions.isEmpty else { return }

            _ = try await self.run(
                [CLIConstants.Attachments.command, CLIConstants.Attachments.Remove.subcommand]
                    + self.reference(to: item, in: project)
                    + positions,
                in: project
            )
        }
    }

    // MARK: Private

    /// The CLI doesn't rename the attachments directory along with the item
    private func moveAttachments(of item: Item, to updatedItem: Item) throws {
        let source = item.attachmentsDirectoryURL
        let destination = updatedItem.attachmentsDirectoryURL
        let fileManager = FileManager.default
        guard source != destination, fileManager.fileExists(atPath: source.path) else { return }

        if fileManager.fileExists(atPath: destination.path) {
            for file in try fileManager.contentsOfDirectory(at: source, includingPropertiesForKeys: nil) {
                try fileManager.moveItem(at: file, to: destination.appendingPathComponent(file.lastPathComponent))
            }
            try fileManager.removeItem(at: source)
        } else {
            try fileManager.moveItem(at: source, to: destination)
        }
    }

    /// The CLI doesn't find templates by ID. Their path is relative, as it prints the path in the form it was given.
    private func reference(to item: Item, in project: Project) -> [String] {
        item.isTemplate
            ? [CLIConstants.ItemReference.file, String(item.filePath.path.dropFirst(project.path.path.count + 1))]
            : [CLIConstants.ItemReference.id, item.id]
    }

    /// Runs the changes to a project one after another, as they would overwrite each other's results otherwise
    private func change<T: Sendable>(
        in project: Project,
        _ operation: @escaping () async throws -> T
    ) async throws
        -> T
    {
        let previousChange = self.lastChanges[project.id]
        let change = Task {
            await previousChange?.value
            return try await operation()
        }
        self.lastChanges[project.id] = Task { _ = try? await change.value }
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
        try await self.change(in: project) {
            let lines = try await self.run(arguments, in: project)
            guard let path = self.itemPaths(in: lines, of: project).first else {
                throw CLIRunner.Error(message: String(
                    localized: "Unexpected response from the queuestack CLI",
                    comment: "Error when the output of the qs command line tool can't be interpreted"
                ))
            }
            return try self.fileReader.readItem(at: path, project: project)
        }
    }

    private func listPaths(flag: String, in project: Project) async throws -> [URL] {
        let lines = try await self.run(
            [CLIConstants.List.command, flag, CLIConstants.List.Flag.noInteractive],
            in: project
        )
        return self.itemPaths(in: lines, of: project)
    }

    private func listRemotePaths(
        flag: String,
        shouldFetch: Bool = false,
        in project: Project
    ) async throws
        -> [URL]
    {
        var arguments = [
            CLIConstants.List.command,
            CLIConstants.remoteFlag,
            flag,
            CLIConstants.List.Flag.noInteractive,
        ]
        if shouldFetch {
            arguments.append(CLIConstants.List.Flag.fetch)
        }
        return try await self.remotePaths(arguments: arguments, in: project)
    }

    private func searchArguments(query: String, isClosed: Bool, isRemote: Bool = false) -> [String] {
        var arguments = [
            CLIConstants.Search.command,
            CLIConstants.Search.Flag.noInteractive,
            CLIConstants.Search.Flag.fullText,
        ]
        if isClosed {
            arguments.append(CLIConstants.Search.Flag.closed)
        }
        if isRemote {
            arguments.append(CLIConstants.remoteFlag)
        }
        return arguments + [CLIConstants.endOfOptions, query]
    }

    private func remotePaths(arguments: [String], in project: Project) async throws -> [URL] {
        let result = try await self.runner.run(arguments: arguments, workingDirectory: project.path)
        if result.isRemoteUnsupportedResult || result.isNoMatchesResult {
            return []
        }
        if let error = result.error {
            throw error
        }
        // Unlike those of local items, the paths are absolute
        return result.lines
            .filter { $0.hasSuffix(CLIConstants.FileConventions.markdownExtensionWithDot) }
            .map { URL(filePath: $0) }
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
