//
//  WindowReader.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 23/12/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import AppKit
import SwiftUI

/// Reports the window that a view is in, which SwiftUI doesn't expose
struct WindowReader {
    let onChange: (NSWindow?) -> Void

    final class ReaderView: NSView {
        var onChange: ((NSWindow?) -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            self.onChange?(self.window)
        }
    }
}

// MARK: NSViewRepresentable

extension WindowReader: NSViewRepresentable {
    func makeNSView(context _: Context) -> ReaderView {
        let view = ReaderView()
        view.onChange = self.onChange
        return view
    }

    func updateNSView(_: ReaderView, context _: Context) {}
}
