//
//  Parser.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import Foundation

/// Parses YAML frontmatter and CLI output
struct Parser {
    struct Error: LocalizedError {
        let message: String
        var errorDescription: String? {
            self.message
        }

        static func invalidFrontmatter(in file: URL) -> Error {
            Error(message: String(
                localized: "Invalid frontmatter in \(file.lastPathComponent)",
                comment: "Error when an item file can't be parsed"
            ))
        }
    }

    // MARK: - Frontmatter Parsing

    struct ParsedItem {
        let id: String
        let title: String
        let author: String
        let createdAt: Date
        let status: Item.Status
        let labels: [String]
        let attachments: [String]
        let frontmatter: String
        let body: String
    }

    /// Keeps the indentation of the first line, which is significant in Markdown
    static func trimmedBody(_ body: String) -> String {
        let trimmedEnd = body.replacing(#/\s+\z/#, with: "")
        return String(trimmedEnd.trimmingPrefix(while: \.isNewline))
    }

    /// Splits off the frontmatter, delimiter lines included. Only whole `---` lines are delimiters, since values
    /// like the title may contain `---` too.
    func splitFrontmatter(from content: String) -> (frontmatter: String, body: String)? {
        // Scalar semantics: by default CRLF is a single character that `\n` doesn't match
        let pattern = #/\A\s*---[ \t]*\r?\n[\s\S]*?\n---[ \t]*(?=\r?\n|\z)/#.matchingSemantics(.unicodeScalar)
        guard let range = content.firstMatch(of: pattern)?.range else { return nil }
        return (String(content[range]), String(content[range.upperBound...]))
    }

    /// Parse a markdown file with YAML frontmatter
    func parseMarkdownFile(content: String, filePath: URL) throws -> ParsedItem {
        guard let (rawFrontmatter, rawBody) = self.splitFrontmatter(from: content) else {
            throw Error.invalidFrontmatter(in: filePath)
        }

        let bodyContent = Self.trimmedBody(rawBody)
        let frontmatter = self.parseYAML(rawFrontmatter)

        guard
            let id = frontmatter["id"] as? String,
            let title = frontmatter["title"] as? String else
        {
            throw Error.invalidFrontmatter(in: filePath)
        }

        let author = frontmatter["author"] as? String ?? String(
            localized: "Unknown",
            comment: "Author of an item without one"
        )
        let statusString = frontmatter["status"] as? String ?? "open"
        let status = Item.Status(rawValue: statusString) ?? .open
        let labels = frontmatter["labels"] as? [String] ?? []
        let attachments = frontmatter["attachments"] as? [String] ?? []

        var createdAt = Date()
        if let dateString = frontmatter["created_at"] as? String {
            createdAt = self.parseDate(dateString) ?? Date()
        }

        return ParsedItem(
            id: id,
            title: title,
            author: author,
            createdAt: createdAt,
            status: status,
            labels: labels,
            attachments: attachments,
            frontmatter: rawFrontmatter,
            body: bodyContent
        )
    }

    /// Extract category from file path (subdirectory name under queuestack/ or its archive)
    func extractCategory(from filePath: URL, project: Project) -> String? {
        let relativePath = filePath.path.replacingOccurrences(of: project.stackURL.path + "/", with: "")
        var directories = relativePath.components(separatedBy: "/").dropLast()

        if directories.first == project.templateDir {
            return nil
        }
        if directories.first == project.archiveDir {
            directories.removeFirst()
        }
        return directories.first
    }

    // MARK: - Simple YAML Parser

    private func parseYAML(_ yaml: String) -> [String: Any] {
        var result: [String: Any] = [:]
        var currentKey: String?
        var lines = yaml.components(separatedBy: .newlines).filter { !$0.allSatisfy(\.isWhitespace) }[...]

        while let line = lines.popFirst() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // Array item (- value)
            if trimmed.hasPrefix("- "), let key = currentKey {
                let value = self.unquote(String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces))
                result[key] = (result[key] as? [String] ?? []) + [value]
                continue
            }

            // Key: value pair
            guard let colonIndex = trimmed.firstIndex(of: ":") else { continue }
            let key = String(trimmed[..<colonIndex]).trimmingCharacters(in: .whitespaces)
            let value = String(trimmed[trimmed.index(after: colonIndex)...]).trimmingCharacters(in: .whitespaces)
            currentKey = key

            if value.isEmpty {
                // An array follows
                continue
            } else if value.wholeMatch(of: #/[|>][+-]?/#) != nil {
                // Block value: the indented lines below, e.g. a title with a line break
                let block = lines.prefix { $0.first?.isWhitespace == true }
                lines = lines.dropFirst(block.count)
                result[key] = block.map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: " ")
            } else if value.hasPrefix("["), value.hasSuffix("]") {
                result[key] = value.dropFirst().dropLast()
                    .matches(of: #/"(?:[^"\\]|\\.)*"|'(?:[^']|'')*'|[^,\s][^,]*/#)
                    .map { self.unquote($0.output.trimmingCharacters(in: .whitespaces)) }
            } else {
                result[key] = self.unquote(value)
            }
        }

        return result
    }

    private func unquote(_ value: String) -> String {
        guard value.count >= 2, let quote = value.first, quote == value.last else { return value }

        let inner = String(value.dropFirst().dropLast())
        switch quote {
        case "'":
            return inner.replacingOccurrences(of: "''", with: "'")
        case "\"":
            // The escapes the CLI writes are valid JSON
            return (try? JSONDecoder().decode(String.self, from: Data(value.utf8))) ?? inner
        default:
            return value
        }
    }

    // MARK: - Date Parsing

    private func parseDate(_ dateString: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        if let date = formatter.date(from: dateString) {
            return date
        }

        // Try without fractional seconds
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: dateString)
    }
}
