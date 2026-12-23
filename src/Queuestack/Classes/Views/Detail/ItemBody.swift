//
//  ItemBody.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import DZFoundation
import SwiftUI

struct ItemBody: View {
    @Environment(WindowState.self) private var windowState

    var body: some View {
        @Bindable var windowState = self.windowState

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(String(localized: "Body", comment: "Body section header"))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                if self.windowState.hasUnsavedBodyChanges {
                    HStack(spacing: 6) {
                        if self.windowState.hasConflictingBodyChanges {
                            Text(String(
                                localized: "Changed outside the app. Saving replaces that version.",
                                comment: "Warning above the body if the file was changed while there are unsaved edits"
                            ))
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .accessibilityIdentifier("ItemBody.conflictLabel")
                        }

                        Circle()
                            .fill(.orange)
                            .frame(width: 6, height: 6)
                            .accessibilityLabel(Text(
                                "Unsaved changes",
                                tableName: "Accessibility",
                                bundle: .main,
                                comment: "Accessibility label for the dot that marks unsaved body changes"
                            ))
                            .accessibilityIdentifier("ItemBody.unsavedChangesIndicator")

                        Button {
                            self.windowState.discardBodyChanges()
                        } label: {
                            Text(String(localized: "Discard", comment: "Discard changes button"))
                                .font(.caption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.orange)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(.orange, lineWidth: 1)
                        )
                        .accessibilityLabel(Text(
                            "Discard changes",
                            tableName: "Accessibility",
                            bundle: .main,
                            comment: "Accessibility label for the button that discards unsaved body changes"
                        ))
                        .accessibilityIdentifier("ItemBody.discardButton")
                    }
                }
            }

            MarkdownTextView(
                text: $windowState.editingBodyText,
                onSave: { self.windowState.saveBodyChanges() }
            )
            .background(.quaternary.opacity(0.5))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .frame(maxHeight: .infinity)
        }
        .frame(maxHeight: .infinity)
    }
}

#Preview {
    ItemBody()
        .environment(WindowState(services: AppServices()))
        .padding()
}
