---
id: '261223-1DZQSYS'
title: 'qs: Mirror the upstream stack and fetch without prompting'
author: Dominic Rodemer
created_at: '2026-12-23T13:04:55.486671Z'
status: closed
labels:
- feature
---


Part of master 261223-1DZQSAE. Depends on 261223-1E6BAY8, which may have moved code named here. Repo: `~/GIT/Projects/CLI/queuestack`.

## Goal

The library part everything else builds on: mirror the upstream's stack folder to disk, find out which of its items matter, and fetch. No user-facing change yet.

## Mirror

- Location: `<git dir>/queuestack/remote/<upstream commit>/`. Ask git for the path (`git rev-parse --git-path queuestack/remote`), since `.git` is a file in worktrees and submodules.
- Contains the whole stack folder of that commit, including archive, templates and attachments. The largest real stack is about 11 MB.
- Built once per commit: write to a temp dir next to it, then rename into place. Several `qs` processes may do this at the same time, so losing the race is not an error. Remove mirrors of other commits afterwards.
- Files are write-protected, so an editor can't silently save changes that would get lost.
- Prototype that worked in a scratch repo, with a separate index so the user's index stays untouched:
  ```bash
  export GIT_INDEX_FILE="$TMP/index"
  git read-tree "$SHA"
  git ls-files -z -- queuestack | git checkout-index -z --stdin --prefix="$TMP/tree/"
  ```
- The mirror survived `git fsck`, `gc --prune=now`, `maintenance run`, `clean -fdx` and `pull`, and `git clone` doesn't copy it.
- The project may be a subdirectory of the repo.
- Building the mirror must not use the network. Check what that means for attachments in Git LFS (`GIT_LFS_SKIP_SMUDGE`).

Pointing a `Config` at the mirror as its project root lets `walk_items`, `walk_archived`, `walk_templates` and `derive_category` (`src/storage/mod.rs`) work unchanged. `derive_category` returns `None` for mirror paths if it gets the local config.

## Which items matter

1. `git diff --no-renames --name-status HEAD...@{upstream} -- <stack>`: changes on the upstream since the merge base. Three dots, so local commits don't show up.
2. Take the added and modified item files and load them from the mirror.
3. ID doesn't exist locally (open, closed or template, in the working tree): **remote-only**, unless the ID already existed at the merge base. In that case it was deleted locally.
4. ID is open locally and closed on the upstream: **closed on remote**.
5. Everything else is dropped. Closing, renaming or re-categorizing shows up as an added file with a known ID.

No git, no upstream, detached HEAD or no merge base: no remote items, no error.

## Fetch

- `git fetch --no-tags --no-write-fetch-head --no-auto-maintenance --no-recurse-submodules <remote of the upstream>`
- Never prompts: `GIT_TERMINAL_PROMPT=0`, `SSH_ASKPASS_REQUIRE=force` with an `SSH_ASKPASS` that fails. Don't set `GIT_SSH_COMMAND`, it would override the user's `core.sshCommand`.
- Has a timeout that also ends the `ssh` child process. TUI and app fetch every minute, so it has to be shorter than that.
- Can't suppress approval dialogs of SSH agents that ask for every use of a key (e.g. 1Password, Secretive). With a fetch every minute they would be a real problem, so check what Dominic uses.
- Fails with git's message.

## Code

- `src/storage/git.rs` runs git through `Command` already. Put the mirror and the selection into a new module next to it.
- `tests/common/mod.rs`: add a helper that creates a bare remote, a `teammate` clone and the project as a clone. Give the clones a local `user.name` and `user.email`.

## Tests

- New open, closed and template item, with category and attachment
- Closed, renamed and re-categorized on the remote
- Deleted locally, then unchanged, edited or renamed on the remote
- Diverged branches: local commits aren't listed
- Uncommitted local item
- No git, no upstream, detached HEAD, unrelated histories
- Project in a subdirectory of the repo, linked worktree, custom `stack_dir`
- Mirror is write-protected, rebuilt after a new commit, and the old one is removed
- Two mirror builds at the same time
- `git status` and the index are unchanged afterwards
- Fetch: works, remote missing, hanging `ssh` (fake command through `core.sshCommand`) runs into the timeout


