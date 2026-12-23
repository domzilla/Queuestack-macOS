//
//  MarkdownNSTextView.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 23/12/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import AppKit

final class MarkdownNSTextView: NSTextView {
    var onSave: (() -> Void)?

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers == "s" {
            self.onSave?()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}
