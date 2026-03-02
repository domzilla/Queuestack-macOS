---
id: '260301-1TGZP2N'
title: Only one window receives file change notifications
author: Dominic Rodemer
created_at: '2026-03-01T16:38:55.757785Z'
status: closed
labels:
- bug
---


## Problem

When multiple windows are open viewing different projects, only one window receives file system change notifications. The other window's item list goes stale and doesn't reflect external changes to markdown files until manually refreshed.

## Root Cause

`ProjectStateManager` owns a single `FSEventWatcher` instance and tracks one `watchedProjectID`. Only the last project to call `startWatching()` gets notifications — the watcher is stopped and restarted each time, replacing the previous watch.

**Flow:**
1. Window A selects Project X → `startWatching(project: X)` begins watching X's directory
2. Window B selects Project Y → `startWatching(project: Y)` stops watching X, starts watching Y
3. Only Project Y's `ProjectState` receives file change callbacks
4. Project X's items go stale in Window A

Even if both windows view the same project, the architecture only supports one active watcher.

## Relevant Files

- `Classes/Services/FSEventWatcher.swift` — Single FSEvents stream, watches one path at a time
- `Classes/State/ProjectStateManager.swift:13-71` — One `watcher` instance, one `watchedProjectID`
- `Classes/State/ProjectState.swift` — `refreshItems(at:)` handles incoming change notifications
- `Classes/State/WindowState.swift` — `handleProjectSelectionChange()` triggers `startWatching()`

## Related

- `260301-1TGZ7KH` — Sidebar group expansion state is shared across all windows (both stem from shared singleton architecture)

## Possible Fix

Support multiple concurrent watchers. Options:
- Give each active project its own `FSEventWatcher` instance (dictionary of watchers keyed by project ID)
- Reference-count watchers so they start when the first window opens a project and stop when the last window closes it
- Alternatively, watch a common parent directory and route events to all matching `ProjectState` instances
