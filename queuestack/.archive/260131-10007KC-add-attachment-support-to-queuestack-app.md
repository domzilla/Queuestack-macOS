---
id: '260131-10007KC'
title: Add attachment support to Queuestack app
author: Dominic Rodemer
created_at: '2026-01-31T09:06:08.769411Z'
status: closed
labels:
- feature
---


## Overview

Add support for viewing and creating attachments in the Queuestack macOS app. The `qs` CLI already supports attachments stored in the item's frontmatter and as files in the queuestack directory.

## Requirements

### Viewing Attachments
- Display list of attachments in the item detail view
- Support two types of attachments:
  - **Files**: Local files stored alongside the item (e.g., screenshots, documents)
  - **URLs**: External links (e.g., GitHub issues, documentation)
- File attachments should be clickable to open in default app or Quick Look
- URL attachments should open in default browser
- Show appropriate icons for file types vs URLs

### Creating Attachments
- Add button/UI to attach files to an item
- Support drag-and-drop of files onto the detail view
- Support adding URL attachments via text input
- Use `qs attachments add` CLI command for adding attachments
- Support removing attachments via `qs attachments remove`

## Implementation Notes

### Data Model
The `Item` model needs to include attachments from frontmatter:
```yaml
attachments:
  - 260131-10007KC-Attachment-1-screenshot.png
  - https://github.com/org/repo/issues/42
```

### CLI Commands
- `qs attachments add --id <id> <file-or-url>` - Add attachment
- `qs attachments remove --id <id> <index>` - Remove by index
- `qs list --attachments --id <id>` - List attachments

### UI Components
1. **AttachmentList** - Shows all attachments for an item
2. **AttachmentRow** - Single attachment with icon, name, and remove button
3. **AddAttachmentButton** - Opens file picker or URL input dialog

### File Handling
- Attachments are stored in the queuestack directory with naming convention: `{item-id}-Attachment-{n}-{filename}`
- Need to resolve relative paths to absolute paths for opening
