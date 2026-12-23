//
//  UnsavedChangesAlertModifier.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 04/02/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import SwiftUI

struct UnsavedChangesAlertModifier: ViewModifier {
    enum Action {
        case save
        case discard
        case cancel
    }

    @Binding var isPresented: Bool
    let onAction: (Action) -> Void

    func body(content: Content) -> some View {
        content
            .alert(
                String(localized: "Unsaved Changes", comment: "Unsaved changes alert title"),
                isPresented: self.$isPresented
            ) {
                Button(String(localized: "Save", comment: "Save button")) {
                    self.onAction(.save)
                }
                .accessibilityIdentifier("UnsavedChangesAlertModifier.saveButton")
                Button(String(localized: "Discard", comment: "Discard button"), role: .destructive) {
                    self.onAction(.discard)
                }
                .accessibilityIdentifier("UnsavedChangesAlertModifier.discardButton")
                Button(String(localized: "Cancel", comment: "Cancel button"), role: .cancel) {
                    self.onAction(.cancel)
                }
                .accessibilityIdentifier("UnsavedChangesAlertModifier.cancelButton")
            } message: {
                Text(String(
                    localized: "Do you want to save your changes?",
                    comment: "Unsaved changes alert message"
                ))
            }
    }
}

extension View {
    func unsavedChangesAlert(
        isPresented: Binding<Bool>,
        onAction: @escaping (UnsavedChangesAlertModifier.Action) -> Void
    )
        -> some View
    {
        self.modifier(UnsavedChangesAlertModifier(isPresented: isPresented, onAction: onAction))
    }
}
