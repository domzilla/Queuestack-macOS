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

**NEVER** test with real `qs` items, neither in the app nor with the CLI:
- Create scratch projects with `qs init` in a temp dir, outside of any repo.
- Only launch and drive Debug builds. They have their own bundle ID, `net.domzilla.queuestack.debug`; `net.domzilla.queuestack` is the user's real app.
- Always set `QSSupportDirectory` to a temp dir (absolute path), so that every run starts with its own sidebar. Release builds ignore it.
  ```bash
  open -g -n --env QSSupportDirectory="$DIR" Queuestack.app
  ```
- To test with an unreleased `qs`, set `QSBinaryPath` to its absolute path the same way. Release builds ignore it.
- To add scratch projects without using the UI, write the sidebar before launching: `defaults write "$DIR/defaults" sidebarTree -data <hex of the JSON-encoded [SidebarNode]>`.
- Afterwards, quit the app and remove the temp dirs.
