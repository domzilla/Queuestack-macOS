---
id: '261223-1E6BAY8'
title: 'qs: Review the whole codebase and fix the findings'
author: Dominic Rodemer
created_at: '2026-12-23T13:08:27.198580Z'
status: open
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

Record here: findings per review with their outcome (fixed, rejected with a reason, or left for Dominic).


