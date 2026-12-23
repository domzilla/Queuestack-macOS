//
//  ContentView.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import SwiftUI

struct ContentView: View {
    @Environment(AppServices.self) private var services
    @State private var windowState: WindowState?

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
                self.windowState = WindowState(services: self.services)
            }
        }
    }
}

#Preview {
    ContentView()
        .environment(AppServices())
}
