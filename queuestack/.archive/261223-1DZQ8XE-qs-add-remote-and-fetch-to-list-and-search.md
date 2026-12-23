---
id: '261223-1DZQ8XE'
title: 'qs: Add --remote and --fetch to list and search'
author: Dominic Rodemer
created_at: '2026-12-23T13:04:55.499468Z'
status: closed
labels:
- feature
---


Part of master 261223-1DZQSAE. Depends on 261223-1DZQSYS. Repo: `~/GIT/Projects/CLI/queuestack`.

## Goal

Make remote items available to scripts, agents and the app.

## Behavior

`qs list --remote` and `qs search --remote` print only items from the upstream:

| Command | Prints |
|---|---|
| `list --remote` | Remote-only open items |
| `list --remote --closed` | Remote-only closed items, and items that are closed on the remote but still open locally |
| `list --remote --templates` | Remote-only templates |
| `search <query> --remote [--closed] [--full-text]` | Same sets, filtered by the query |

- `--label`, `--author`, `--category` and `--sort` work as usual.
- `--no-interactive` prints **absolute** paths into the mirror, one per line. The git dir can be outside the project (worktrees, submodules), so relative paths wouldn't always work.
- Without `--fetch` it uses the last fetched state and never touches the network.
- `--fetch` requires `--remote` and fetches first. If fetching fails, the command fails with that error and prints no list. The caller can run it again without `--fetch`.
- Without git or an upstream it behaves like an empty list, also with `--fetch`.
- Without `--remote` the output of all `--no-interactive` commands stays exactly as it is.

## Items in the mirror are read-only

- `update`, `close`, `reopen` and `attachments add/remove` with `--file <mirror path>` must refuse with a clear message that the item has to be pulled first. Write protection alone isn't enough, since moving a file only needs a writable directory.
- `list --meta` and `list --attachments` with `--file <mirror path>` work, including the category.

`ItemRef::resolve` in `src/storage/mod.rs` is where all of these resolve their item.

## Code

- Arguments: `src/main.rs` (`Commands::List`, `Commands::Search`)
- `ListOptions`, `collect_items`, `execute_items`, `execute_templates` in `src/commands/list.rs`
- `src/commands/search.rs`

## Docs

`README.md`, command list and output table in `CLAUDE.md`, `CHANGELOG.md`. Mention that completions have to be regenerated with `qs setup`, and that fetching moves the remote-tracking branch, which weakens a plain `git push --force-with-lease`.

## Tests

- Each row of the table, plus the filters
- An item closed on the remote is in `--remote --closed`, but not in `--remote`
- Output format: plain, absolute paths, "No items found." if empty (`tests/output_format.rs`)
- `--fetch` finds an item pushed after the clone, without `--fetch` it stays unknown
- Failing fetch: non-zero exit, no list
- All changing commands refuse a mirror path and leave the mirror unchanged
- `list` without `--remote` ignores remote items


