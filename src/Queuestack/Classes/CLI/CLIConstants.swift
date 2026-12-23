//
//  CLIConstants.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 04/02/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import Foundation

/// Structure mirrors the CLI command hierarchy
nonisolated enum CLIConstants {
    /// Homebrew's locations on Apple silicon and Intel
    private static let binaryPaths = ["/opt/homebrew/bin/qs", "/usr/local/bin/qs"]

    static var defaultBinaryPath: String {
        self.binaryPaths.first { FileManager.default.fileExists(atPath: $0) } ?? self.binaryPaths[0]
    }

    enum FileConventions {
        static let markdownExtension = "md"

        static let markdownExtensionWithDot = ".md"

        static let configFileName = ".queuestack"

        /// Global configuration, relative to the home directory
        static let globalConfigPath = ".config/queuestack/config"

        static let attachmentDirectorySuffix = ".attachments"

        enum DefaultDirectories {
            static let stack = "queuestack"
            static let archive = ".archive"
            static let templates = ".templates"
        }

        enum URLScheme {
            static let http = "http://"
            static let https = "https://"
        }

        /// Attachments can be markdown files too, so the extension alone doesn't identify an item
        static func isItemFile(_ path: String) -> Bool {
            path.hasSuffix(self.markdownExtensionWithDot) && !self.isInsideAttachmentDirectory(path)
        }

        static func isInsideAttachmentDirectory(_ path: String) -> Bool {
            "\(path)/".contains("\(self.attachmentDirectorySuffix)/")
        }
    }

    /// How `update`, `close`, `reopen` and `attachments` refer to an item
    enum ItemReference {
        static let id = "--id"
        static let file = "--file"
    }

    /// Everything after it is a value, even if it starts with a dash
    static let endOfOptions = "--"

    enum List {
        static let command = "list"

        /// Printed instead of the labels or categories if there are none
        static let emptyMessages = ["No labels found.", "No categories found."]

        enum Flag {
            static let open = "--open"
            static let closed = "--closed"
            static let templates = "--templates"
            static let labels = "--labels"
            static let categories = "--categories"
            static let noInteractive = "--no-interactive"
        }
    }

    enum Search {
        static let command = "search"

        enum Flag {
            static let fullText = "--full-text"
            static let closed = "--closed"
            static let noInteractive = "--no-interactive"
        }

        enum ExitCode {
            static let noMatches: Int32 = 1
        }

        static let noMatchesMessage = "No items found"
    }

    enum New {
        static let command = "new"

        enum Flag {
            static let label = "--label"
            static let category = "--category"
            static let asTemplate = "--as-template"
            static let noInteractive = "--no-interactive"
        }
    }

    enum Update {
        static let command = "update"

        enum Flag {
            static let title = "--title"
            static let label = "--label"
            static let removeLabel = "--remove-label"
            static let category = "--category"
            static let removeCategory = "--remove-category"
        }
    }

    enum Close {
        static let command = "close"
    }

    enum Reopen {
        static let command = "reopen"
    }

    enum Attachments {
        static let command = "attachments"

        enum Add {
            static let subcommand = "add"
        }

        enum Remove {
            static let subcommand = "remove"
        }
    }
}
