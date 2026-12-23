---
id: '261223-1E6BAY8'
title: 'qs: Review the whole codebase and fix the findings'
author: Dominic Rodemer
created_at: '2026-12-23T13:08:27.198580Z'
status: closed
labels:
- task
---


Part of master 261223-1DZQSAE. First sub-item: the feature builds on the result. Repo: `~/GIT/Projects/CLI/queuestack`.

## Goal

`qs` never had a proper code review. Review all of it (about 16,000 lines of Rust including tests) and fix what's found, before remote items are added.

## Steps

1. Run the `review` skill at high effort on the whole codebase.
2. Check each finding against the code, then fix the confirmed ones.
3. Quality gate: `cargo fmt --check && cargo clippy -- -D warnings && cargo build && cargo test`.
4. Run `/code-review high` on the whole codebase, including the fixes from step 2. By default it only looks at the current diff, so pass the paths. Pre-existing bugs are left out by default, so pass `--include-pre-existing`.
5. Check and fix again, then run the quality gate again.

The order matters: `review` covers standards, design and platform and may restructure code, `code-review` then looks for bugs in the result.

## Rules

- Fix root causes. Bug fixes get a test that fails without the fix.
- Behavior the app and scripts depend on stays as it is: commands, flags, exit codes, `--no-interactive` output and the messages the app matches (`CLIConstants.swift` in the app's repo: "No items found", "No labels found.", "No categories found.").
- If a fix would change that behavior or needs a bigger redesign, ask Dominic first.
- User-facing fixes go into `CHANGELOG.md`.
- Don't commit unless Dominic says so. Suggest a commit after steps 3 and 5, so that the feature starts from a clean state.

## Also check

`260131-20R0DGJ` in the `qs` repo (Markdown attachments create duplicate item IDs) is still open, but attachments live in their own `.attachments` directory by now and `src/storage/mod.rs` skips those. Find out whether it can be closed.

## Result

Done on 2026-12-23. The quality gate passes after all three rounds (271 tests, plus the doc test). A fixed set of commands run with the old and the new binary prints the same output, apart from the quotes in item files (see "Behavior changes").

### 1. `review` (standards, design, platform), whole codebase

Fixed bugs, with a test each unless noted:

- `update --title` left the attachments behind.
- `update --category` and `--remove-category` moved closed items and templates to the open items.
- `--id` found nothing with other `id_pattern`s than the default, also with the examples in the config file.
- The edit wizard had its own, incomplete version of `update`: file not renamed, labels and category not normalized (`../x` left the stack), removed attachments kept, copy errors and `Ctrl+Alt+S` ignored.
- The wizard lost a template's file attachments (wrong directory) and labels no item used yet.
- `qs setup` wrote invalid TOML if a value contains quotes, like the documented `nvim -c ":normal G"`. Saving the user name removed all comments.
- `new --no-interactive` could open the wizard or ask for a name (no test, needs a terminal).
- `new` stored repeated labels, and blank ones with `--from-template`.
- `list --label` and `--category` didn't normalize their values, `list --templates` ignored all filters.
- One-word slugs of templates were never matched.
- Filter overlay: with more than 8 labels or categories, the cursor left the visible rows. Table header of `qs list` was shifted by 3 columns (no test). `Ctrl+C` did nothing while a new label or category was typed (no test).

Found and fixed while checking the findings:

- Moving or creating an item replaced an existing file.
- Saving an item deleted fields that `qs` doesn't know.
- `attachments remove` deleted the original file if an attachment was written by hand as a path.
- A failed or unsupported attachment (like a directory) left the previous ones without an entry in the item.
- An empty `--id ""` matched the only item.
- `close` and `reopen` turned templates into items and moved files of other projects into this one.
- `update --remove-label` couldn't remove labels written by hand.
- `qs list | head -1` crashed with "Broken pipe".
- A project inside of a directory named `*.attachments` had no items.
- Long text in TUI inputs didn't scroll. If the terminal couldn't be set up, it stayed in raw mode (no test).

Dependencies:

- `serde_yml` replaced by `yaml_serde`: it's unsound and unmaintained (RUSTSEC-2025-0067, -0068), and a new release build would have picked up version 0.0.13 with a different YAML library.
- `Cargo.lock` was ignored by git, so that every release resolved its own versions. It's no longer ignored and has to be committed. The workflows build with `--locked`.
- `thiserror` (unused) and `dirs` (covered by the standard library) removed. `rust-version` is 1.88, which the dependencies need, instead of 1.75.

Restructured: one flow each for creating, changing and moving items, one filter and one item table for CLI and TUI, shared popup and key handling, dead code and comments that restated the code removed. Tests that couldn't fail were rewritten or deleted, `cargo test` no longer opens the TUI or puts files in the Trash. README, AGENTS.md and ARCHITECTURE.md corrected where they didn't match the code.

Rejected:

- Circular dependencies between modules (`ui`/`tui`, `config`/`storage`, `item`/`storage`): only moves code around, no concrete cost.
- Remove the tick of the TUI event loop: 261223-1DZQSZY needs it to fetch every minute.
- `ItemRef` instead of `id` and `file` in the argument structs, own types for attachments, `LoadedItem` with a category: large changes for little gain. The duplicated clap arguments in `main.rs` are merged.
- `search` fails instead of listing several matches if it's piped without `--no-interactive`: exit codes stay, and the message says what to do.
- Active items are found one directory level deeper than closed ones: changing it would hide items.
- File attachments copied from a template get a second counter (`1-1-a.png`): cosmetic, and the fix changes the output of `new`.
- Doc comments for every field and an example in every file header: the names say enough, and no file in the repo has an example.

### 2. `/code-review high --include-pre-existing` on `src`, `tests` and `Cargo.toml`

17 findings, all confirmed. Fixed with a test each unless noted:

- Edit wizard: an attachment that was removed and entered again was deleted.
- Unknown fields: an item with a very large number or a repeated field disappeared from the lists, and `1.10` became `1.1`. They're kept as text now.
- If an item file couldn't be written, `close` moved it to the archive with an open status.
- The new git test failed during `git commit -a`, as the pre-commit hook passes on `GIT_INDEX_FILE`.
- `attachments add` could replace a file that isn't listed in the item.
- The edit wizard overwrote changes made to the file while it was open.
- A failed template attachment left the previous ones without an entry in the item.
- A category named like a custom archive or template directory put open items there.
- With a pattern that is only a date, `--id` matched the first word of the title.
- Items whose file was renamed couldn't be found by ID.
- A global config with both `default_id_pattern` and `id_pattern` broke every command.
- Wizard: attachments typed but not confirmed were dropped, and the last ones of a long list weren't visible.
- An empty `$VISUAL` prevented the editor from opening.
- `list --meta | head -1` crashed.

Not fixed: colored lines in the output of `new --no-interactive --attachment`, see below.

### 3. `/code-review` on the uncommitted changes

4 findings, all confirmed and fixed, with tests that fail without the fix:

- Edit wizard: saving removed a label completely if the file listed it twice. Only labels that are missing in the wizard's result are removed now.
- Edit wizard: the files of removed attachments were deleted before the item was saved, so a failing edit left entries without a file. They're deleted last now. `attachments remove` had the same order, and both deleted a file that the item still listed a second time. `attachments add` no longer copies files if the item can't be saved.
- Unknown fields were dropped if they don't parse on their own, like an alias to an anchor on a known field, and names with a colon (`dc:title`) weren't recognized. Names are read up to the first colon followed by whitespace now. If the fields can't be kept, saving fails and the file stays as it was.
- Edit wizard: an attachment that couldn't be copied discarded all other changes. They're applied now, and the error is reported afterwards.

### Behavior changes, by Dominic's grant to use own judgement

- `id`, `created_at` and similar values are written without quotes, so the next change to an item shows them in its diff once. That's how `yaml_serde` writes them. The app reads both.
- `close` and `reopen` refuse templates and files outside of the project, because items were lost that way.
- `new --no-interactive` fails without a title or user name instead of asking. The same goes for a missing user name with `interactive = false`.
- Categories with the name of the archive or template directory are refused, because their items would count as closed.
- `list --templates` applies the filters that it accepted, but ignored.
- Items with unknown fields that can't be kept (YAML anchors and aliases) can only be changed by editing the file, because `qs` would lose data otherwise.

### Left for Dominic

- `new --no-interactive` prints colored `+ …` lines before the path if there are attachments, and `list --categories --no-interactive` prints nothing if no item has a category. Both contradict AGENTS.md, but the master says that this output must not change.
- `chrono` is unmaintained since 2026 (RUSTSEC-2026-0543), without a known vulnerability. The successor is `jiff`, which formats dates differently.
- `ratatui` 0.29 uses a version of `lru` with advisories. According to the dependency review, version 0.30 doesn't.
- The app's workaround `moveAttachments` in `Service.swift` isn't needed anymore once the new `qs` is released. It does no harm.

### 260131-20R0DGJ

Fixed since 0.5.6. Checked with the dev build in a scratch project: after attaching a Markdown file with its own frontmatter, only the item is listed, and `update`, `close` and `reopen` find it by ID. The item is closed. `queuestack/` is ignored by git in the `qs` repo, so there's nothing to commit for it.
