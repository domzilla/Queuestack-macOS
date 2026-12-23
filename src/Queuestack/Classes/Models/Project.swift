//
//  Project.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import Foundation

nonisolated struct Project: Identifiable, Hashable, Codable {
    let id: UUID
    var name: String
    var path: URL
    var stackDir: String
    var archiveDir: String
    var templateDir: String

    init(
        id: UUID = UUID(),
        name: String,
        path: URL,
        stackDir: String = CLIConstants.FileConventions.DefaultDirectories.stack,
        archiveDir: String = CLIConstants.FileConventions.DefaultDirectories.archive,
        templateDir: String = CLIConstants.FileConventions.DefaultDirectories.templates
    ) {
        self.id = id
        self.name = name
        self.path = path
        self.stackDir = stackDir
        self.archiveDir = archiveDir
        self.templateDir = templateDir
    }

    // MARK: Accessors

    var stackURL: URL {
        self.path.appendingPathComponent(self.stackDir)
    }

    var templateURL: URL {
        self.stackURL.appendingPathComponent(self.templateDir)
    }

    /// Whether the folder was deleted, as opposed to being unavailable, e.g. on an unmounted volume
    var isDeleted: Bool {
        let parent = self.path.deletingLastPathComponent().path
        return !FileManager.default.fileExists(atPath: self.path.path)
            && FileManager.default.fileExists(atPath: parent)
            && parent != "/Volumes"
    }

    // MARK: Public

    /// - Returns: The project with the CLI's copy of the remote stack as its stack, or `nil` if the file isn't in one
    func mirror(containing file: URL) -> Project? {
        // Commits have at least 40 digits (SHA-1). A category can be called `remote` too.
        let mirrorsPath = CLIConstants.FileConventions.remoteMirrorsPath
        guard
            let pattern = try? Regex(
                "(.+/\(mirrorsPath)/[0-9a-f]{40,})/([^/]+)/.+",
                as: (Substring, Substring, Substring).self
            ),
            let match = file.path.wholeMatch(of: pattern) else { return nil }

        var mirror = self
        mirror.path = URL(filePath: String(match.1))
        mirror.stackDir = String(match.2)
        return mirror
    }

    /// Reads the directory names the way the CLI does: the project's config overrides the global one
    mutating func resolveDirectories() {
        let projectConfig = self.path.appendingPathComponent(CLIConstants.FileConventions.configFileName)
        guard FileManager.default.fileExists(atPath: projectConfig.path) else { return }

        let globalConfig = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(CLIConstants.FileConventions.globalConfigPath)
        let configs = [projectConfig, globalConfig].compactMap { try? String(contentsOf: $0, encoding: .utf8) }

        func directory(_ key: String, default defaultName: String) -> String {
            configs.lazy.compactMap { Self.configValue(for: key, in: $0) }.first ?? defaultName
        }

        typealias Defaults = CLIConstants.FileConventions.DefaultDirectories
        self.stackDir = directory("stack_dir", default: Defaults.stack)
        self.archiveDir = directory("archive_dir", default: Defaults.archive)
        self.templateDir = directory("template_dir", default: Defaults.templates)
    }

    static func from(url: URL) throws -> Project {
        let configPath = url.appendingPathComponent(CLIConstants.FileConventions.configFileName)
        guard FileManager.default.fileExists(atPath: configPath.path) else {
            throw ProjectAdditionError.notQueuestackProject(name: url.lastPathComponent)
        }

        var project = Project(name: url.lastPathComponent, path: url)
        project.resolveDirectories()
        return project
    }

    // MARK: Private

    private static func configValue(for key: String, in config: String) -> String? {
        let pattern = "(?m)^\\s*\(key)\\s*=\\s*(?:\"([^\"]+)\"|'([^']+)')"
        guard
            let regex = try? NSRegularExpression(pattern: pattern),
            let match = regex.firstMatch(in: config, range: NSRange(config.startIndex..., in: config)) else
        {
            return nil
        }
        return (Range(match.range(at: 1), in: config) ?? Range(match.range(at: 2), in: config))
            .map { String(config[$0]) }
    }
}
