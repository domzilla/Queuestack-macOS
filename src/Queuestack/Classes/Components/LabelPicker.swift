//
//  LabelPicker.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 23/12/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import SwiftUI

/// A picker for selecting existing and adding new labels
struct LabelPicker: View {
    let labels: [String]
    @Binding var selectedLabels: Set<String>
    /// The label being typed, for the owner to include if it wasn't added explicitly
    @Binding var newLabelText: String

    private var allLabels: [String] {
        self.selectedLabels.union(self.labels).sorted()
    }

    var body: some View {
        if self.allLabels.isEmpty {
            Text(String(localized: "No labels yet", comment: "No labels placeholder"))
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("LabelPicker.noLabelsLabel")
        } else {
            FlowLayout(spacing: 4) {
                ForEach(self.allLabels, id: \.self) { label in
                    LabelToggleButton(
                        label: label,
                        isSelected: self.selectedLabels.contains(label)
                    ) {
                        self.selectedLabels.formSymmetricDifference([label])
                    }
                }
            }
        }

        HStack {
            TextField(
                String(localized: "New label...", comment: "New label placeholder"),
                text: self.$newLabelText
            )
            .textFieldStyle(.roundedBorder)
            .accessibilityLabel(Text(
                "New label",
                tableName: "Accessibility",
                bundle: .main,
                comment: "Accessibility label for the field that names a new label"
            ))
            .accessibilityIdentifier("LabelPicker.newLabelField")

            Button(String(localized: "Add", comment: "Add label button")) {
                self.selectedLabels.formUnion(Self.labels(byAdding: self.newLabelText, to: []))
                self.newLabelText = ""
            }
            .disabled(self.newLabelText.trimmingCharacters(in: .whitespaces).isEmpty)
            .accessibilityLabel(Text(
                "Add label",
                tableName: "Accessibility",
                bundle: .main,
                comment: "Accessibility label for the button that adds the typed label"
            ))
            .accessibilityIdentifier("LabelPicker.addLabelButton")
        }
    }

    static func labels(byAdding newLabelText: String, to labels: Set<String>) -> Set<String> {
        let label = newLabelText.trimmingCharacters(in: .whitespaces)
        return label.isEmpty ? labels : labels.union([label])
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 8) {
        LabelPicker(
            labels: ["bug", "feature"],
            selectedLabels: .constant(["bug"]),
            newLabelText: .constant("")
        )
    }
    .padding()
    .frame(width: 300)
}
