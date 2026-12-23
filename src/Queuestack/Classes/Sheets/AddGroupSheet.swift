//
//  AddGroupSheet.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import SwiftUI

struct AddGroupSheet: View {
    @Environment(WindowState.self) private var windowState
    @Environment(\.dismiss) private var dismiss

    @State private var groupName = ""
    @FocusState private var isNameFocused: Bool

    var body: some View {
        VStack(spacing: 16) {
            Text(String(localized: "New Group", comment: "New group sheet title"))
                .font(.headline)

            self.nameField

            self.buttons
        }
        .padding()
        .frame(width: 300)
        .onAppear {
            self.isNameFocused = true
        }
    }

    // MARK: Private

    private func createGroup() {
        let name = self.groupName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }

        self.windowState.services.projects.addGroup(name: name)
        self.dismiss()
    }

    private var nameField: some View {
        TextField(
            String(localized: "Group Name", comment: "Group name text field placeholder"),
            text: self.$groupName
        )
        .textFieldStyle(.roundedBorder)
        .focused(self.$isNameFocused)
        .accessibilityLabel(Text(
            "Group name",
            tableName: "Accessibility",
            bundle: .main,
            comment: "Accessibility label for the field that names the new group"
        ))
        .accessibilityIdentifier("AddGroupSheet.groupNameField")
    }

    private var buttons: some View {
        HStack {
            Button(String(localized: "Cancel", comment: "Cancel button")) {
                self.dismiss()
            }
            .keyboardShortcut(.cancelAction)
            .accessibilityIdentifier("AddGroupSheet.cancelButton")

            Spacer()

            Button(String(localized: "Create", comment: "Create button")) {
                self.createGroup()
            }
            .keyboardShortcut(.defaultAction)
            .disabled(self.groupName.trimmingCharacters(in: .whitespaces).isEmpty)
            .accessibilityLabel(Text(
                "Create",
                tableName: "Accessibility",
                bundle: .main,
                comment: "Accessibility label for the button that creates the item or group"
            ))
            .accessibilityIdentifier("AddGroupSheet.createButton")
        }
    }
}
