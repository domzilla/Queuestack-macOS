//
//  QueuestackApp.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import AppKit
import Sparkle
import SwiftUI

@main
struct QueuestackApp: App {
    private static let mainWindowID = "main"

    @Environment(\.openWindow) private var openWindow
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @State private var updateController = UpdateController()
    @FocusedValue(\.windowState) private var focusedWindowState

    var body: some Scene {
        WindowGroup(id: Self.mainWindowID) {
            ContentView()
                .environment(self.appDelegate.services)
        }
        .defaultSize(width: 1100, height: 700)
        .commands {
            CommandGroup(after: .appInfo) {
                Button(String(localized: "Check for Updates…", comment: "Menu item to check for app updates")) {
                    self.updateController.checkForUpdates()
                }
                .disabled(!self.updateController.canCheckForUpdates)
                .accessibilityIdentifier("QueuestackApp.checkForUpdatesButton")
            }

            // Replace default "New Window" (⌘N) with ⇧⌘N
            CommandGroup(replacing: .newItem) {
                Button(String(localized: "New Item…", comment: "Menu item to create item")) {
                    self.focusedWindowState?.presentedSheet = .newItem
                }
                .keyboardShortcut("n", modifiers: [.command])
                .disabled(self.focusedWindowState?.selectedProject == nil)
                .accessibilityIdentifier("QueuestackApp.newItemButton")

                Button(String(localized: "New Template…", comment: "Menu item to create template")) {
                    self.focusedWindowState?.presentedSheet = .newTemplate
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])
                .disabled(self.focusedWindowState?.selectedProject == nil)
                .accessibilityIdentifier("QueuestackApp.newTemplateButton")

                Divider()

                Button(String(localized: "New Window", comment: "Menu item to create new window")) {
                    self.openWindow(id: Self.mainWindowID)
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                .accessibilityIdentifier("QueuestackApp.newWindowButton")

                Button(String(localized: "New Tab", comment: "Menu item to create new tab")) {
                    self.openTab()
                }
                .keyboardShortcut("t", modifiers: [.command])
                .accessibilityIdentifier("QueuestackApp.newTabButton")
            }

            CommandGroup(before: .toolbar) {
                Button(String(localized: "Refresh", comment: "Menu item to reload local and remote items")) {
                    Task { await self.focusedWindowState?.refresh() }
                }
                .keyboardShortcut("r", modifiers: [.command])
                .disabled(self.focusedWindowState?.canRefresh != true)
                .accessibilityIdentifier("QueuestackApp.refreshButton")

                Divider()
            }
        }
    }

    // MARK: Private

    private func openTab() {
        let action = #selector(NSResponder.newWindowForTab(_:))
        guard
            let windowController = NSApp.target(forAction: action) as? NSWindowController,
            let window = windowController.window else
        {
            self.openWindow(id: Self.mainWindowID)
            return
        }

        // The new window isn't a tab yet, unless the system's tab preference already made it one
        windowController.newWindowForTab(nil)
        if let newWindow = NSApp.mainWindow, newWindow != window {
            window.addTabbedWindow(newWindow, ordered: .above)
        }
    }
}
