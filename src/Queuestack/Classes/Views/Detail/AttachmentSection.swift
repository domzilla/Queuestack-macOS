//
//  AttachmentSection.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import DZFoundation
import SwiftUI

struct AttachmentSection: View {
    @Environment(WindowState.self) private var windowState

    @State private var isShowingURLAlert = false
    @State private var urlText = ""
    @State private var runningOperations = 0
    @State private var isShowingAttachmentError = false
    @State private var attachmentErrorMessage = ""

    let item: Item

    var body: some View {
        self.content
            .alert(
                String(localized: "Add URL", comment: "Add URL alert title"),
                isPresented: self.$isShowingURLAlert
            ) {
                self.urlAlertControls
            } message: {
                Text(String(localized: "Enter a URL to attach", comment: "Add URL alert message"))
            }
            .alert(
                String(localized: "Cannot Add Attachment", comment: "Attachment error alert title"),
                isPresented: self.$isShowingAttachmentError
            ) {
                Button(String(localized: "OK", comment: "OK button"), role: .cancel) {}
                    .accessibilityIdentifier("AttachmentSection.attachmentErrorOKButton")
            } message: {
                Text(self.attachmentErrorMessage)
            }
    }

    // MARK: Private

    private var headerView: some View {
        HStack {
            Text(String(localized: "Attachments", comment: "Attachments section header"))
                .font(.headline)

            Spacer()

            if !self.item.isRemote {
                self.addMenu
            }
        }
    }

    private var addMenu: some View {
        Menu {
            Button {
                self.pickFile()
            } label: {
                HStack {
                    Image(systemName: "doc")
                    Text(String(localized: "Add File…", comment: "Add file attachment menu item"))
                }
            }
            .accessibilityIdentifier("AttachmentSection.addFileButton")

            Button {
                self.isShowingURLAlert = true
            } label: {
                HStack {
                    Image(systemName: "link")
                    Text(String(localized: "Add URL…", comment: "Add URL attachment menu item"))
                }
            }
            .accessibilityIdentifier("AttachmentSection.addURLButton")
        } label: {
            Image(systemName: "plus.circle")
                .foregroundStyle(.secondary)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(self.runningOperations > 0)
        .accessibilityLabel(Text(
            "Add attachment",
            tableName: "Accessibility",
            bundle: .main,
            comment: "Accessibility label for the menu that adds a file or URL attachment"
        ))
        .accessibilityIdentifier("AttachmentSection.addMenu")
    }

    private func attachmentURL(for attachment: String) -> URL {
        self.item.attachmentsDirectoryURL.appendingPathComponent(attachment)
    }

    private func openAttachment(at index: Int) {
        let attachment = self.item.attachments[index]
        if Item.isURL(attachment: attachment) {
            if let url = URL(string: attachment) {
                NSWorkspace.shared.open(url)
            }
        } else {
            let fileURL = self.attachmentURL(for: attachment)
            if FileManager.default.fileExists(atPath: fileURL.path) {
                NSWorkspace.shared.open(fileURL)
            } else {
                DZLog("Attachment file not found: \(fileURL.path)")
            }
        }
    }

    private func revealInFinder(at index: Int) {
        let attachment = self.item.attachments[index]
        let fileURL = self.attachmentURL(for: attachment)
        if FileManager.default.fileExists(atPath: fileURL.path) {
            NSWorkspace.shared.activateFileViewerSelecting([fileURL])
        }
    }

    private func copyPath(at index: Int) {
        let attachment = self.item.attachments[index]
        let textToCopy: String = if Item.isURL(attachment: attachment) {
            attachment
        } else {
            self.attachmentURL(for: attachment).path
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(textToCopy, forType: .string)
    }

    private func deleteAttachments(at indices: Set<Int>) {
        let attachments = indices.map { self.item.attachments[$0] }
        self.perform {
            try await self.windowState.currentProjectState?.removeAttachments(attachments, from: self.item)
        }
    }

    private func perform(_ operation: @escaping () async throws -> Void) {
        self.runningOperations += 1
        Task {
            do {
                try await operation()
            } catch {
                self.windowState.presentError(error)
            }
            self.runningOperations -= 1
        }
    }

    private func pickFile() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true

        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }

        self.addFiles(panel.urls)
    }

    private func addFiles(_ urls: [URL]) {
        self.perform {
            try await self.windowState.currentProjectState?.addAttachments(urls.map(\.path), to: self.item)
        }
    }

    private func addURL() {
        let urlString = self.urlText.trimmingCharacters(in: .whitespaces)
        self.urlText = ""

        guard !urlString.isEmpty else { return }

        guard
            let url = URL(string: urlString),
            let scheme = url.scheme?.lowercased(),
            ["http", "https"].contains(scheme) else
        {
            self.attachmentErrorMessage = String(
                localized: "Invalid URL format",
                comment: "Error when URL format is invalid"
            )
            self.isShowingAttachmentError = true
            return
        }

        self.perform {
            // The CLI only recognizes lowercase schemes as URLs
            try await self.windowState.currentProjectState?.addAttachments(
                [scheme + urlString.dropFirst(scheme.count)],
                to: self.item
            )
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 8) {
            self.headerView

            if self.item.attachments.isEmpty {
                Text(String(localized: "No attachments", comment: "Empty attachments placeholder"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("AttachmentSection.emptyLabel")
            } else {
                AttachmentTableView(
                    attachments: self.item.attachments,
                    attachmentsDirectoryURL: self.item.attachmentsDirectoryURL,
                    isEditable: !self.item.isRemote,
                    onOpen: { self.openAttachment(at: $0) },
                    onDelete: { self.deleteAttachments(at: $0) },
                    onRevealInFinder: { self.revealInFinder(at: $0) },
                    onCopyPath: { self.copyPath(at: $0) },
                    onFilesDropped: { self.addFiles($0) }
                )
            }
        }
    }

    @ViewBuilder
    private var urlAlertControls: some View {
        TextField(
            String(localized: "URL", comment: "Title of the field for the URL to attach"),
            text: self.$urlText,
            prompt: Text(verbatim: "https://example.com")
        )
        .accessibilityLabel(Text(
            "URL",
            tableName: "Accessibility",
            bundle: .main,
            comment: "Accessibility label for the field that holds the URL to attach"
        ))
        .accessibilityIdentifier("AttachmentSection.urlTextField")
        Button(String(localized: "Cancel", comment: "Cancel button"), role: .cancel) {
            self.urlText = ""
        }
        .accessibilityIdentifier("AttachmentSection.urlAlertCancelButton")
        Button(String(localized: "Add", comment: "Add button")) {
            self.addURL()
        }
        .accessibilityIdentifier("AttachmentSection.urlAlertAddButton")
    }
}

#Preview {
    AttachmentSection(item: Item.placeholder())
        .environment(WindowState(services: AppServices()))
        .padding()
}
