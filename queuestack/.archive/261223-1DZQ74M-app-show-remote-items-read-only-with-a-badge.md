---
id: '261223-1DZQ74M'
title: 'App: Show remote items read-only with a badge'
author: Dominic Rodemer
created_at: '2026-12-23T13:04:55.532546Z'
status: closed
labels:
- feature
---


Part of master 261223-1DZQSAE. Depends on 261223-1DZQQYF.

## Goal

Show remote items in the existing lists and make clear that they can't be changed before pulling.

## Item list

- Remote items appear in Open, Closed and Templates, sorted and filtered like local ones (`WindowState.filteredItems`).
- `ItemRow`: cloud badge for remote items, and a different mark for local items that were closed on the remote. Both with a tooltip and an accessibility label.
- Context menu in `ItemTable`: no Edit, Close, Reopen, Delete or Show in Finder for remote items. Don't show an empty menu.

## Detail

- `ItemDetailView`: no Close or Reopen button for remote items. Say that the item is only on the remote and has to be pulled to change it.
- `ItemBody` / `MarkdownTextView`: selectable, but not editable (`isEditable` is always `true` today). Unsaved changes can't occur.
- `AttachmentSection` / `AttachmentTableView`: opening, revealing and copying the path work with the mirrored files. Adding, dropping and deleting don't.
- When a pull turns the selected item into a local one, it becomes editable without selecting it again.
- Local items closed on the remote: say so in the detail view. Everything stays editable.

## Refresh

- Refresh button in the window and a menu item with a shortcut (⌘R). Both reload the local items and fetch the remote ones of the current project. Disabled without a project.
- Projects without git or an upstream: Refresh reloads the local items.
- Show that a manual refresh is running, without hiding or blocking the list. The automatic fetch every minute must not flicker or move anything.
- Selection, scroll position, unsaved edits and open sheets survive a refresh.

## Global search

- `WindowState.performGlobalSearch` also runs `qs search --remote` and adds remote items with the badge. It never fetches.
- Templates are filtered in the app, since the CLI can't search them. Include remote ones.
- Selecting a remote result opens its project and selects the item.

## Guides

- Read `~/Agents/Guides/accessibility-guide.md` and the Swift style guide first.
- New strings: `localize` skill. The app only has English so far.
- `CHANGELOG.md` through the changelog skill, `README.md` if it lists features.

## Verification

Debug build without warnings, `swiftformat .`. The behavior is tested in 261223-1DZQS6P.


