# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.2.2] - 2026-12-25

### Fixed
- Fixed windows and tabs reopening empty instead of with their selected project.

## [1.2.1] - 2026-12-25

### Added
- Added a label filter to the item list, which shows items that have any of the selected labels.

### Changed
- Made the checkmark in the app icon green.

### Fixed
- New items and templates are no longer hidden from the list by an active filter or search.

## [1.2.0] - 2026-12-24

### Added
- Accessibility labels and identifiers for the sidebar, item list, item detail, attachment and sheet controls, so VoiceOver announces them correctly.
- Added window tabs, which open with File > New Tab (⌘T) or the plus button in the tab bar.
- Added items that only exist on the git remote to the lists and to global search, marked with a cloud and read-only until you pull them.
- Added a mark for open items that were closed on the git remote.
- Added View > Refresh (⌘R) and a toolbar button, which reload the local and remote items of the project.

### Changed
- Redesigned the app icon, including a dedicated look for the Dark, Clear and Tinted icon styles.
- Updated Sparkle to 2.11.1, which includes security fixes for the update process.

### Fixed
- The detail view no longer keeps showing an item after it was closed or reopened outside the app.
- The unsaved changes alert now appears right away when an item with unsaved edits is closed or reopened.
- Closing the window or quitting with unsaved edits now asks whether to save them.
- Unsaved edits are no longer lost when the item's file is deleted or moved outside the app, when its project is deselected or removed, or when saving fails.
- Undo no longer applies edits of the previously selected item to the current one.
- Saving an item whose title contains `---` no longer wipes its author, date, status and labels.
- Saving with ⌘S no longer moves the cursor or removes trailing line breaks.
- Quotes and dashes are no longer replaced with typographic ones while typing.
- Projects with several hundred items no longer hang while loading.
- Projects that can't be loaded now show the reason instead of an empty list.
- Projects on unmounted volumes are no longer removed from the sidebar.
- Failed operations, like closing, deleting or attaching, now show an error.
- New items and templates now open in the front window only.
- New labels show up in the New Item sheet, and typed labels and categories are applied without clicking Add.
- The Edit Item sheet no longer closes when the project reloads.
- Deleting an item no longer deselects another one.
- Closed items keep their category.
- Custom stack, archive and template directories are fully supported, including those from the global configuration.
- Titles and searches starting with a dash work, and titles and labels containing quotes are displayed correctly.
- Opening a global search result from another project no longer shows an empty body.
- Global search no longer shows results of the previous query.
- Dragging a project down in the sidebar no longer drops it one position too low.
- Collapsing a group no longer closes the selected project.
- Discarding edits now restores the current file content if the item was also changed outside the app.
- The app now finds the queuestack CLI on Intel Macs.
- Renamed folders and projects opened through symbolic links are now updated correctly.
- Bold italic text is highlighted correctly in the editor.
- The editor now warns if a file was changed outside the app while there are unsaved edits.
- Templates can be edited and have attachments again, and no longer offer to be closed.
- Renaming an item no longer loses its attachments.
- Labels in inline lists and titles with line breaks are read correctly, and saving keeps the indentation of the first line.
- Items created while a project is loading no longer go missing, and attaching several files in a row no longer loses any.
- A category filter no longer hides all templates.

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
