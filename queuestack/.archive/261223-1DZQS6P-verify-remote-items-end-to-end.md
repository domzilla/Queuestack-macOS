---
id: '261223-1DZQS6P'
title: Verify remote items end-to-end
author: Dominic Rodemer
created_at: '2026-12-23T13:04:55.543419Z'
status: closed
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


## Result

Verified on 2026-12-23 with qs da51040 (dev build) and the app at 8a72f23 (Debug build). **All cases passed, no bugs found, no code changed.**

Setup: scripted scratch projects with a local bare remote and a teammate clone each, a temp `HOME`, `QSSupportDirectory` and `QSBinaryPath`. The app ran `qs` through a wrapper script that logged every call, and the scratch remotes logged every `upload-pack`. That's where the fetch times come from. The app was driven with real clicks and keys, and read through the accessibility tree and screenshots.

| Case | CLI | TUI | App |
|---|---|---|---|
| New open, closed and template item | Listed by `--remote`, `--closed`, `--templates`. `update`, `close`, `reopen`, `attachments` refuse them | `remote` mark, popup has only View and Cancel, `:w` fails | Cloud badge in all three lists, read-only |
| Category, labels, attachment | `--label`, `--category`, `--meta`, `--attachments` | Shown, offered in the filter | Shown, found by label, category filter works, attachment opens |
| Open locally, closed on the remote | In `--remote --closed`, `update` works | `closed` mark, all actions | Mark and note. Body and attachments can be changed |
| Renamed or re-categorized | No duplicate | No duplicate | No duplicate |
| Deleted locally (committed and uncommitted), changed on the remote | Not listed | Not listed | Not listed |
| Diverged branches | Only the teammate's changes | Same | Same |
| No git, no upstream, detached HEAD | Local items, no error, also with `--fetch` | Same, `r` works | Same, Refresh works |
| Remote missing | Plain list works, `--fetch` fails with git's message | Silent, `r` shows the error | Known items stay, Refresh shows the error |
| Hangs (`core.sshCommand`) | Ends after 30 s | Usable, `Ctrl+C` leaves no process behind | Usable, "git fetch timed out" 30 s after the fetch started |
| Asks for a password (SSH and HTTP) | Fails at once | Same | Same, no prompt |

App only:

| Case | Actual |
|---|---|
| 1. Push while the app runs | After Refresh right away. Without it at the next fetch, 60 s after the last one, also while the app is in the background |
| 2. Remote item | Typing, ⌘V, ⌘Z and ⌘S change nothing, text can be copied. No context menu, no Close or Reopen. Attachments: open, Show in Finder and Copy work. No add menu, ⌘⌫ does nothing, a dropped file is refused (a local item accepted the same drop) |
| 3. `git pull` | Badge and note disappear, the selected item is editable without selecting it again |
| 4. Fetches | Every 60 to 64 s. None in 70 s while hidden or minimized, or in a background tab. Fetches right after activation, within 5 s after unminimizing. None if reactivated or selected again within a minute |
| 5. Two windows | One fetch, both updated, for the automatic one and for Refresh |
| 6. Unsaved changes | Kept when remote items arrive. Kept with "Changed outside the app" when a pull changes the same item. An open New Item sheet keeps its text |
| 7. Global search | Finds remote open, closed and template items without fetching, and opens them, also in a project that was never opened. Items closed on the remote but open locally aren't in Closed |
| 8. qs 0.5.7 | Local items and search work, no remote items, no error, also after Refresh |
| 9. Accessibility | Labels and identifiers of badge, mark, notes and refresh button are in the tree. In global search the row reads "Remote open, Only on the git remote" |

Also checked:

- Refresh button: spinner while refreshing, no element in the toolbar moves, disabled with the value "In progress". Button, ⌘R and menu item work, all disabled without a project. Tooltips of badge, mark and button appear.
- Edit an item, switch to a branch without it, ⌘Z until unchanged, Refresh, ⇧⌘Z: the text comes back. ⌘S writes the file again.
- Project in a subdirectory and in a linked worktree (CLI and app).
- `git status` in all projects shows only what the test steps changed themselves.

Noticed, not changed:

- `~/.gitignore` on this Mac ignores `**/queuestack/**/*.attachments/`, so file attachments of new items never get to the remote. A remote item then lists an attachment whose file is missing, and opening or revealing it does nothing (same as for a missing local file).
- `:w!` in vim overwrites the write-protected copy of a remote item. The change is lost with the next commit on the remote.
- Quitting the app during a hanging fetch leaves that `qs` and `ssh` running until the fetch times out.
- The error alert closes with Escape, but not with Return.
- The identifier `QueuestackApp.refreshButton` isn't in the accessibility tree. Neither are those of the other menu commands, like New Item, so this isn't specific to Refresh.

Not tested: a real SSH login (skipped by Dominic), dialogs of SSH agents, VoiceOver's speech itself, opening a URL attachment, and the scroll position of the app's list after a refresh.
