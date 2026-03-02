---
id: '260301-1TGZ7KH'
title: Sidebar group expansion state is shared across all windows
author: Dominic Rodemer
created_at: '2026-03-01T16:38:55.121887Z'
status: closed
labels:
- bug
---


## Problem

When multiple windows are open, expanding or collapsing a sidebar group in one window causes the same group to expand/collapse in all other windows. Each window should maintain its own independent sidebar expansion state.

## Root Cause

All windows share a single `AppServices` instance, which contains one `ProjectManager`. The sidebar tree (including `Group.isExpanded`) is stored in `UserDefaults` under key `"sidebarTree"` — a global, app-wide store.

**Flow:**
1. User toggles a group in Window A
2. `SidebarOutlineView` calls `ProjectManager.setGroupExpanded()` on the shared instance
3. `saveSidebarTree()` writes to `UserDefaults`
4. All windows reference the same `ProjectManager.sidebarTree`, so `restoreExpansionState()` syncs them

## Relevant Files

- `Classes/State/AppServices.swift` — Shared singleton passed to all windows via `.environment()`
- `Classes/State/ProjectManager.swift:33-58` — `loadSidebarTree()` / `saveSidebarTree()` using `UserDefaults`
- `Classes/Models/Group.swift:18` — `isExpanded` property on `Group`
- `Classes/Views/Sidebar/SidebarOutlineView.swift:460-476` — `restoreExpansionState()` applies shared state
- `Classes/Views/ContentView.swift:38` — `columnVisibility` is correctly per-window (`@State`)

## Related

- `260301-1TGZP2N` — Only one window receives file change notifications (both stem from shared singleton architecture)

## Possible Fix

Decouple per-window expansion state from the persisted sidebar tree. Options:
- Store expansion state in per-window `WindowState` instead of on the `Group` model
- Use `@SceneStorage` for per-window persistence
- Keep `Group.isExpanded` in `UserDefaults` only as the default for new windows, but let each window override it locally
