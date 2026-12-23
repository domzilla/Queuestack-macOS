---
id: '261223-1DZQSAE'
title: Show items that exist only on the git remote
author: Dominic Rodemer
created_at: '2026-12-23T13:04:55.470791Z'
status: closed
labels:
- master
---


## Master

Most Queuestack projects live in a git repo. Items that were pushed by someone else (or another machine) are invisible until the user pulls. Show them in the `qs` CLI, the `qs` TUI and the app, without touching the working tree.

`qs` lives in `~/GIT/Projects/CLI/queuestack`. All items of this master, including the ones for `qs`, are tracked here in the app's repo.

### Decisions (Dominic, 2026-12-23)

- The logic belongs in `qs`. The app only wraps it and contains no git code.
- `qs` mirrors the upstream's stack folder to real files, so that CLI, TUI and app read remote items like any other item.
- Remote items are mixed into the existing lists with a badge. There is no separate "Remote" list.
- Local items that were closed on the remote are flagged. They stay editable.
- The TUI gets full support, not just the CLI output.
- There is no Pull button.
- TUI and app have a manual Refresh that reloads local and remote items.
- TUI and app fetch automatically every minute while a project is shown. The app also fetches when a project is selected or the app becomes active, unless the last fetch is less than a minute old.
- `qs` never had a proper code review. That comes first, so that the feature builds on reviewed code.

The mirror location `.git/queuestack/remote/<commit>/` was recommended over `~/Library/Caches` because it needs no cleanup logic. Dominic answered "ok".

### Terms

- **Upstream**: `@{upstream}` of the current branch. Other branches are out of scope.
- **Remote-only item**: on the upstream, its ID doesn't exist locally, and it wasn't deleted locally.
- **Closed on remote**: open locally, but closed on the upstream since the branches diverged.

### Rules

- Work the sub-items in order.
- Follow the `CLAUDE.md` of the repo you're changing. The quality gate for `qs` is `cargo fmt --check && cargo clippy -- -D warnings && cargo build && cargo test`.
- Never test with real items or real remotes. Use a local bare repo in a temp dir.
- Output of existing `--no-interactive` commands must not change. Scripts and agents pass those paths on to `update` and `close`.
- Nothing may ever prompt for credentials or block a list on the network.

### Sub-items

- [x] 261223-1E6BAY8 — qs: Review the whole codebase and fix the findings
- [x] 261223-1DZQSYS — qs: Mirror the upstream stack and fetch without prompting
- [x] 261223-1DZQ8XE — qs: Add --remote and --fetch to list and search
- [x] 261223-1DZQSZY — qs: Show remote items in the TUI
- [x] 261223-1DZQQYF — App: Load remote items through qs
- [x] 261223-1DZQ74M — App: Show remote items read-only with a badge
- [x] 261223-1DZQS6P — Verify remote items end-to-end

### Release

`qs` has to be released before the app, since the app uses the installed `qs`. Releasing is up to Dominic.


