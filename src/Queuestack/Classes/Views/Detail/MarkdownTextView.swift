//
//  MarkdownTextView.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 01/03/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import AppKit
import SwiftUI

struct MarkdownTextView {
    @Binding var text: String
    let isEditable: Bool
    var onSave: () -> Void

    final class Coordinator: NSObject {
        let parent: MarkdownTextView
        let highlighter = MarkdownHighlighter()
        var isUpdating = false

        /// Not the window's, so that it can be cleared without affecting other views
        let undoManager = UndoManager()

        init(_ parent: MarkdownTextView) {
            self.parent = parent
        }
    }
}

// MARK: NSViewRepresentable

extension MarkdownTextView: NSViewRepresentable {
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder

        let textView = MarkdownNSTextView()
        textView.delegate = context.coordinator
        textView.isRichText = false
        // Would change code and frontmatter-like text while typing
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.allowsUndo = true
        textView.font = NSFont.monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        textView.textColor = .labelColor
        textView.drawsBackground = false
        textView.isEditable = self.isEditable
        textView.isSelectable = true
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainerInset = NSSize(width: 4, height: 8)
        textView.textContainer?.widthTracksTextView = true
        textView.onSave = self.onSave
        textView.setAccessibilityLabel(NSLocalizedString(
            "Body",
            tableName: "Accessibility",
            comment: "Accessibility label for the markdown editor holding the item body"
        ))
        textView.setAccessibilityIdentifier("MarkdownTextView.textView")

        textView.textStorage?.delegate = context.coordinator.highlighter

        textView.string = self.text

        scrollView.documentView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? MarkdownNSTextView else { return }

        textView.onSave = self.onSave

        if textView.isEditable != self.isEditable {
            textView.isEditable = self.isEditable
            // Undo changes the text even if it isn't editable
            context.coordinator.undoManager.removeAllActions()
        }

        // Only push external changes (avoid loop from our own textDidChange)
        if !context.coordinator.isUpdating, textView.string != self.text {
            context.coordinator.isUpdating = true
            textView.string = self.text
            // The text may belong to another item now
            context.coordinator.undoManager.removeAllActions()
            context.coordinator.isUpdating = false
        }
    }
}

// MARK: NSTextViewDelegate

extension MarkdownTextView.Coordinator: NSTextViewDelegate {
    func undoManager(for _: NSTextView) -> UndoManager? {
        self.undoManager
    }

    func textDidChange(_ notification: Notification) {
        guard !self.isUpdating, let textView = notification.object as? NSTextView else { return }

        // Force text layout to complete synchronously.
        // Without this, the layout manager defers recalculation after
        // font-attribute changes from the highlighter, causing the
        // NSTextView frame to jump asynchronously — visible as
        // scroll flicker on word-boundary characters (space).
        if let textLayoutManager = textView.textLayoutManager {
            textLayoutManager.ensureLayout(for: textLayoutManager.documentRange)
        } else if
            let layoutManager = textView.layoutManager,
            let textContainer = textView.textContainer
        {
            layoutManager.ensureLayout(for: textContainer)
        }

        self.isUpdating = true
        self.parent.text = textView.string
        self.isUpdating = false
    }
}
