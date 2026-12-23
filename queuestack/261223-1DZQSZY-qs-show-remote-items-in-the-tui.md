---
id: '261223-1DZQSZY'
title: 'qs: Show remote items in the TUI'
author: Dominic Rodemer
created_at: '2026-12-23T13:04:55.510925Z'
status: open
labels:
- feature
---

Part of master 261223-1DZQSAE. Depends on 261223-1DZQ8XE. Repo: `~/GIT/Projects/CLI/queuestack`.

## Goal

Full support for remote items in the interactive lists, without a flag.

## Behavior

- Interactive `qs list` (open, `--closed`, `--templates`, `--labels`, `--categories`) and `qs search` show remote-only items together with the local ones, marked as remote.
- Local items that were closed on the remote are marked as well. They keep all their actions.
- The marks are readable without color.
- With `--remote`, only the items from the upstream are shown.
- The filter overlay offers the labels and categories of remote items too.
- Popup for a remote item: only View and Cancel. View opens the write-protected mirror file in the editor.
- Opening a list never waits for the network.
- `qs search` with a single match opens it directly, also if it's a remote item.

### Refresh

- `r` in the item list reloads the local items from disk right away, then fetches in the background and updates the remote ones. It's listed in the footer.
- The same happens automatically: a first fetch after the list opened, then one every minute while it's open.
- One fetch at a time. `r` during a fetch reloads the local items and doesn't start a second one.
- The list stays usable and shows that it's fetching.
- A failed fetch keeps the known remote items. After `r` the error is shown, an automatic fetch stays silent.
- Selection (by ID) and active filter are kept, and the labels and categories of the filter are updated.
- An open popup or filter overlay isn't closed or changed. If its item is gone or changed by then, the action must not hit another item.
- Projects without git or an upstream: `r` reloads the local items, nothing is fetched.
- Quitting doesn't wait for a running fetch and leaves no `git` or `ssh` process behind.

## Code

- `src/tui/screens/item_actions.rs`: `ItemInfo`, `build_popup_items`, `handle_browsing`, footer with the key hints. `ItemActionScreen::new` derives the category with the local config, which returns `None` for mirror paths.
- `src/ui.rs`: `select_item` formats its own rows for the label, category and search lists. `execute_templates` in `src/commands/list.rs` does too.
- The event loop (`src/tui/mod.rs`, `src/tui/event.rs`) sends a `Tick` every 100 ms. Run the fetch on a thread and pick up its result on a tick.
- `ItemActionScreen` gets its items once and refers to them by index (`filtered_indices`, `item_index`). Refreshing needs a way to load them again, and `ItemActionScreen::rebuild_display_list` resets the selection.
- The lists for labels, categories, templates and search are plain selection screens that are only open briefly. Refresh is only needed in the item list.

## Docs

`README.md` and `CHANGELOG.md`.

## Tests

- Unit tests for the popup actions of remote, local and closed-on-remote items
- Unit tests for updating the list while a filter is active and an item is selected
- Run it in `tmux` against a scratch project with a bare remote: marks, View (the editor can't save), filter by a label that only a remote item has, `r` after a push from the other clone, `r` after a local file was added, changed and deleted, automatic fetch after a minute, `r` with a missing and with a hanging remote, an update while popup and filter are open, quitting while fetching
- `git pull` in the scratch project: the item becomes a normal one


