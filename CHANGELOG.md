# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Accessibility labels and identifiers for the sidebar, item list, item detail, attachment and sheet controls, so VoiceOver announces them correctly.

### Changed
- Redesigned the app icon, including a dedicated look for the Dark, Clear and Tinted icon styles.

### Fixed
- The detail view no longer keeps showing an item after it was closed or reopened outside the app.
- The unsaved changes alert now appears right away when an item with unsaved edits is closed or reopened.
- Saving an item whose title contains `---` no longer wipes its author, date, status and labels.
- Unsaved edits are no longer lost when the item's file is deleted outside the app or when saving fails.
- Opening a global search result from another project no longer shows an empty body.
- Titles and labels containing quotes are displayed correctly.
- Discarding edits now restores the current file content if the item was also changed outside the app.
- Cancelling a project change no longer selects the search result later on.
- Unsaved edits can now be saved when the project is deselected or removed.
- Saving right after an item was moved outside the app no longer creates a duplicate.

## [1.1.0] - 2026-03-02

### Added
- Markdown syntax highlighting in the item body editor, including italic blockquote (`>`) styling.

### Changed
- Redesigned item list rows: category pill plus title on the first line and label pills on the second, with rows that adapt to content height.
- Markdown editor now uses SF Mono and dynamic system colors so highlighting works in both light and dark mode.

### Fixed
- Typing a space in the body editor no longer causes scroll flicker.
- Sidebar group expansion is now tracked per window instead of synchronizing across all open windows.
- All open windows now receive file change notifications for their selected project, not just one.
- Sidebar data is no longer overwritten with an empty array when the persisted JSON fails to decode; an alert is shown instead.

## [1.0.1] - 2026-02-20

### Fixed
- Empty categories and labels now appear in the New Item sheet by being fetched from the CLI and merged with item-derived counts.

## [1.0.0] - 2026-02-10

### Added
- Initial release of the Queuestack macOS app, a three-panel UI for the `qs` CLI.
- Project sidebar with nested groups for organizing queuestack projects, backed by NSOutlineView for native drag and drop (reorder, move between groups, drop folders from Finder).
- Item list with Open/Closed/Templates filtering and local search.
- Item detail view with an editable markdown body that saves on Cmd+S, item switch, or view disappear, with an unsaved indicator and Save/Discard/Cancel confirmation when switching away.
- New Item and Edit Item sheets with label and category management.
- Global search across all projects, with an Open/Closed/Template scope filter, debounced typing, and inline results in the sidebar.
- Attachment management in the item detail view, with URL and file attachments, multi-selection, drag and drop, context menu actions (Show in Finder, Copy Path/URL, Delete), and Cmd+Backspace to delete.
- Quick Look preview for attachments via the Space bar, with arrow-key navigation while open.
- "Check for Updates..." menu item via Sparkle.
- File > New Template menu command.
- Real-time updates via FSEvents-based file watching.

### Changed
- Group renaming uses inline editing instead of a popup dialog.
- Window tabbing is disabled; the app uses separate windows.
- Item deletion also trashes the attachments directory if present.
- Selection uses native macOS selection colors.
- Updated attachment path resolution for `qs` 0.5.0.
- Default window size set to 1100 x 700 with a sensible sidebar width on first launch.

### Fixed
- Renaming an item no longer shows a spurious file-not-found error.
- Quick Look panel now resizes properly when navigating between attachments of different sizes.
- Selecting search results within the same project now works correctly.
