//
//  ItemRow.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 01/03/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import SwiftUI

struct ItemRow: View {
    @Environment(WindowState.self) private var windowState

    let item: Item

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            self.titleLine
            if !self.item.labels.isEmpty {
                self.labelsLine
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: Private

    private var titleLine: some View {
        HStack(spacing: 6) {
            if let category = self.item.category {
                self.categoryPill(category)
            }
            Text(self.item.title)
                .font(.body)
                .lineLimit(1)
                .accessibilityIdentifier("ItemRow.titleLabel")
            Spacer(minLength: 0)
            if self.item.isRemote {
                RemoteBadge()
            } else if self.windowState.currentProjectState?.isClosedOnRemote(self.item) == true {
                self.closedOnRemoteIndicator
            }
            if !self.item.attachments.isEmpty {
                Image(systemName: "paperclip")
                    .foregroundStyle(.secondary)
                    .font(.caption)
                    .accessibilityLabel(Text(
                        "Has attachments",
                        tableName: "Accessibility",
                        bundle: .main,
                        comment: "Accessibility label for the paperclip shown on items that have attachments"
                    ))
                    .accessibilityIdentifier("ItemRow.attachmentIndicator")
            }
        }
    }

    private var closedOnRemoteIndicator: some View {
        Image(systemName: "archivebox")
            .foregroundStyle(.secondary)
            .font(.caption)
            .help(String(
                localized: "Closed on the git remote",
                comment: "Tooltip for the mark on open items that were closed on the git remote"
            ))
            .accessibilityLabel(Text(
                "Closed on the git remote",
                tableName: "Accessibility",
                bundle: .main,
                comment: "Accessibility label for the mark on open items that were closed on the git remote"
            ))
            .accessibilityIdentifier("ItemRow.closedOnRemoteIndicator")
    }

    private var labelsLine: some View {
        FlowLayout(spacing: 4) {
            ForEach(self.item.labels.sorted(), id: \.self) { label in
                self.labelPill(label)
            }
        }
    }

    private func categoryPill(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(.secondary.opacity(0.5))
            )
            .accessibilityIdentifier("ItemRow.categoryPill")
    }

    private func labelPill(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.deterministic(from: text).opacity(0.75))
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .accessibilityIdentifier("ItemRow.labelPill")
    }
}

#Preview {
    List {
        ItemRow(item: Item(
            id: "1",
            title: "Fix the heartbeat skip when disconnected",
            author: "dom",
            createdAt: .now,
            status: .open,
            labels: ["bug", "feature"],
            attachments: [],
            category: "backend",
            body: "",
            filePath: URL(fileURLWithPath: "/tmp/1.md"),
            isTemplate: false
        ))

        ItemRow(item: Item(
            id: "2",
            title: "Upgrade @slack/bolt to 4.7.0",
            author: "dom",
            createdAt: .now,
            status: .open,
            labels: ["task"],
            attachments: ["file.png"],
            category: nil,
            body: "",
            filePath: URL(fileURLWithPath: "/tmp/2.md"),
            isTemplate: false
        ))

        ItemRow(item: Item(
            id: "3",
            title: "Upgrade @slack/bolt to 4.7.0",
            author: "dom",
            createdAt: .now,
            status: .open,
            labels: [],
            attachments: [],
            category: nil,
            body: "",
            filePath: URL(fileURLWithPath: "/tmp/3.md"),
            isTemplate: false
        ))

        ItemRow(item: Item(
            id: "4",
            title: "Fix the heartbeat skip when disconnected",
            author: "dom",
            createdAt: .now,
            status: .open,
            labels: ["bug", "P0", "regression", "v2.1", "needs-review", "security"],
            attachments: [],
            category: "backend",
            body: "",
            filePath: URL(fileURLWithPath: "/tmp/4.md"),
            isTemplate: false
        ))
    }
    .listStyle(.inset)
    .environment(WindowState(services: AppServices()))
}
