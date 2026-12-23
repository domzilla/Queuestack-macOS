//
//  AppDelegate.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 23/12/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import AppKit

final class AppDelegate: NSObject {
    let services = AppServices()
}

// MARK: NSApplicationDelegate

extension AppDelegate: NSApplicationDelegate {
    func applicationDidFinishLaunching(_: Notification) {
        Task {
            // Checks more often than it fetches, as windows can be shown or hidden at any time
            while !Task.isCancelled {
                self.services.fetchRemoteItems()
                try? await Task.sleep(for: .seconds(5), tolerance: .seconds(1))
            }
        }
    }

    func applicationDidBecomeActive(_: Notification) {
        self.services.fetchRemoteItems()
    }

    func applicationShouldTerminate(_: NSApplication) -> NSApplication.TerminateReply {
        let unsavedWindows = self.services.windowStates.allObjects.filter(\.hasUnsavedBodyChanges)
        guard !unsavedWindows.isEmpty else { return .terminateNow }

        let alert = NSAlert()
        alert.messageText = String(localized: "Unsaved Changes", comment: "Unsaved changes alert title")
        alert.informativeText = String(
            localized: "Do you want to save your changes?",
            comment: "Unsaved changes alert message"
        )
        alert.addButton(withTitle: String(localized: "Save", comment: "Save button"))
            .setAccessibilityIdentifier("AppDelegate.saveBeforeQuittingButton")
        alert.addButton(withTitle: String(localized: "Cancel", comment: "Cancel button"))
            .setAccessibilityIdentifier("AppDelegate.cancelQuittingButton")
        let discardButton = alert.addButton(withTitle: String(localized: "Discard", comment: "Discard button"))
        discardButton.hasDestructiveAction = true
        discardButton.setAccessibilityIdentifier("AppDelegate.discardBeforeQuittingButton")

        switch alert.runModal() {
        case .alertFirstButtonReturn:
            // Try all windows, even if saving one of them fails
            let results = unsavedWindows.map { $0.saveBodyChanges() }
            return results.allSatisfy(\.self) ? .terminateNow : .terminateCancel
        case .alertThirdButtonReturn:
            return .terminateNow
        default:
            return .terminateCancel
        }
    }
}
