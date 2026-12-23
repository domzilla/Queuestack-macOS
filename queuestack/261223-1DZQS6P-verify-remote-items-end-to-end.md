---
id: '261223-1DZQS6P'
title: Verify remote items end-to-end
author: Dominic Rodemer
created_at: '2026-12-23T13:04:55.543419Z'
status: open
labels:
- test
---

Part of master 261223-1DZQSAE. Last sub-item: the master closes only after this passed.

## Setup

A script creates everything in a temp dir, so that each run starts fresh:

- `remote.git`: bare repo, used as the remote
- `teammate/`: clone to push from
- `project/`: clone that `qs` and the app open

Create the project with `qs init`. Never use real items or real remotes.

App: Debug build only, through the `run-macos` skill, with `QSSupportDirectory` set to a temp dir and the Debug override for the `qs` path set to the new build (see 261223-1DZQQYF). Dominic agreed to running the app for this on 2026-12-23. The TUI runs in `tmux`.

## Cases

Check each one in the CLI, the TUI and the app:

| Case | Expected |
|---|---|
| New open, closed and template item on the remote | Listed with a badge, read-only |
| With category, labels and attachment | Shown and filterable, attachment opens |
| Open locally, closed on the remote | Local item flagged, still editable |
| Renamed or re-categorized on the remote | No duplicate |
| Deleted locally, still on the remote | Doesn't come back |
| Diverged branches | Only changes of the remote |
| No git, no upstream, detached HEAD | Same as before this feature |
| Remote missing | Local items load, manual refresh shows an error |
| Remote hangs or asks for a password | No prompt, no freeze, ends with the timeout |

Hanging and password prompts can be simulated with a fake command in `core.sshCommand` of the scratch project.

App only:

1. Push from `teammate/` while the app runs: the item appears with a badge after Refresh, and without it within about a minute.
2. Select it: body, attachments, context menu and detail view allow no changes.
3. `git pull` in `project/`: the badge disappears and the selected item becomes editable.
4. Switch to another app and back: fetches, but not again within a minute. No fetches while the window is minimized.
5. Two windows with the same project: one fetch, both update.
6. Unsaved changes in a local item while remote items arrive: nothing is lost.
7. Global search finds a remote item and opens it.
8. With the installed older `qs`: no remote items, no error.
9. VoiceOver labels of badge and mark are in the accessibility tree.

After each run: `git status` in `project/` shows nothing caused by `qs` or the app.

## Optional

A real login over SSH isn't covered by a local remote. A throwaway repo on Dominic's NAS would cover it. Ask first.

## Cleanup

Quit the app, end the `tmux` sessions and remove the temp dirs. Record steps, results and found problems here.


