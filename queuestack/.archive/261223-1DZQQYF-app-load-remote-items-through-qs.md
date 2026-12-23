---
id: '261223-1DZQQYF'
title: 'App: Load remote items through qs'
author: Dominic Rodemer
created_at: '2026-12-23T13:04:55.521627Z'
status: closed
labels:
- feature
---


Part of master 261223-1DZQSAE. Depends on 261223-1DZQ8XE.

## Goal

The app knows the remote items of a project and keeps them up to date. The UI follows in 261223-1DZQ74M.

## Service

- `Service` (`Classes/CLI/Service.swift`) gets a call for the remote items: `qs list --remote --no-interactive`, also with `--closed` and `--templates`, optionally with `--fetch`. Add the flags to `CLIConstants`.
- `itemPaths(in:of:)` appends every path to the project's path. Paths of remote items are absolute.
- `FileReader` and `Parser.extractCategory` derive category and template state from the project's path. For remote items the mirror is the root, not the project.
- `Item` needs to know that it is remote.
- An older `qs` rejects `--remote` as an unexpected argument. Treat that as "no remote items", without an error.

## State

- `ProjectState` keeps remote items separate from `openItems`, `closedItems` and `templateItems`, so that code changing items never gets one by accident.
- An item from `--remote --closed` whose ID is open locally isn't a separate item. It flags the local one as closed on the remote.
- `labels` and `categories` include those of remote items. `item(withID:)` finds them.
- After a pull, the file watcher reports the new files. An ID that exists locally replaces its remote item right away, and the selection stays.
- The mirror path changes with every remote commit, the ID doesn't.

## Loading and fetching

- Local items load first and never wait for remote ones.
- Then remote items without `--fetch`, then with `--fetch`.
- Fetch every minute for each project shown in a visible window. No fetching for other projects, or while all windows of a project are hidden or minimized.
- Also fetch when a project is selected and when the app becomes active, unless its last fetch is less than a minute old.
- One fetch per project at a time, also with several windows.
- A manual refresh reloads the local items and fetches right away, regardless of the interval. The file watcher normally keeps local items current, but it can miss changes, e.g. on network volumes.
- A failed fetch keeps the known remote items. It stays silent in the background, and a manual refresh reports the error.

## Debug builds

`CLIConstants.defaultBinaryPath` only knows the Homebrew locations. To test with an unreleased `qs`, let Debug builds take the path from an environment variable, like `QSSupportDirectory` in `UserDefaults+Queuestack.swift`. Release builds ignore it. Ask Dominic to add it to `CLAUDE.md`.

## Verification

Debug build without warnings, `swiftformat .`. The behavior is tested in 261223-1DZQS6P.


