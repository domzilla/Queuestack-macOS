//
//  ContentView.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import SwiftUI

struct ContentView: View {
    private enum Keys {
        static let selectedProjectID = "selectedProjectID"
    }

    @Environment(AppServices.self) private var services
    @State private var windowState: WindowState?
    @SceneStorage(Keys.selectedProjectID) private var storedProjectID: String?

    var body: some View {
        SwiftUI.Group {
            if let windowState = self.windowState {
                WindowContent(windowState: windowState)
                    .environment(windowState)
                    .focusedSceneValue(\.windowState, windowState)
            }
        }
        .task {
            if self.windowState == nil {
                let windowState = WindowState(services: self.services)
                windowState.restoreProjectSelection(id: self.storedProjectID.flatMap(UUID.init(uuidString:)))
                self.windowState = windowState
            }
        }
        .onChange(of: self.windowState?.selectedProjectID) { _, newID in
            self.storedProjectID = newID?.uuidString
        }
    }
}

#Preview {
    ContentView()
        .environment(AppServices())
}
