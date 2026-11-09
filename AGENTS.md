# Queuestack - AGENTS.md

## Project Overview
A native macOS SwiftUI app providing a three-panel UI for the `qs` CLI tool. Wraps the CLI for all data operations (list, search, create, update, close, reopen) rather than reimplementing business logic. Body edits are written directly to markdown files since the CLI has no "edit body" command.

## Dependencies
Before implementing, it is **mandatory** to get a quick overview of the local frameworks this project links (sources in `~/GIT/Libraries/` and `~/GIT/Epics/Libraries/`).

**Always ask before modifying framework code** — changes can affect other apps.

## Guides (MANDATORY)
Read `~/Agents/Guides/xcode-project-guide.md` in full before planning or editing anything.

Read these in full before touching the matching code:
- Swift style (`.swift`): `~/Agents/Style/swift-swiftui-style-guide.md`
- Accessibility (UI code, XIBs, storyboards): `~/Agents/Guides/accessibility-guide.md`

## Testing (MANDATORY)
No test targets exist in this project.
