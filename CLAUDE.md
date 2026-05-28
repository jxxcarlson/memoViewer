# memoViewer

A lightweight macOS app for viewing, editing, and approving the markdown memo
files produced by **openclaw** (a separate, voice-driven ingester). memoViewer
is read / edit / approve only — it does not ingest voice or append memos.

**Source of truth: [SPEC.md](./SPEC.md).** This file is a pointer plus session
conventions; the spec wins on any conflict.

## Stack

- macOS 14+, SwiftUI, Swift 5.x
- No third-party dependencies (Apple frameworks only) for v1
- Sandboxed app; security-scoped bookmarks for workspace folders

## Repo layout

```
memoViewer/
├── memoViewerApp.swift
├── ContentView.swift
├── Models/      — per SPEC.md §1: Workspace, MemoFile, Entry, Tag
├── Views/       — one view per file, named XxxView.swift
├── Services/    — parser, file watcher, bookmark + state persistence
└── Assets.xcassets/
```

## Build / test / run

```bash
xcodebuild -project memoViewer.xcodeproj -scheme memoViewer build
xcodebuild -project memoViewer.xcodeproj -scheme memoViewer test
open memoViewer.xcodeproj      # then ⌘R in Xcode
```

## Conventions

- One SwiftUI view per file. View files end in `View.swift`.
- Markdown rendering: start with `Text(AttributedString(markdown:))`.
  Only revisit if tables / code blocks force the issue.
- Tag parsing: `tag:NAME` inline, `NAME` matches `[A-Za-z0-9_-]+`.
  Case-insensitive for indexing; original case preserved for display.
- Memo files: only `YYYY-MM-DD.md` at the top level of `memos/` or
  `memos-archive/`. Everything else in those folders is openclaw's — ignore.
- New-entry header on write: `## HH:MM — Topic` (em-dash, zero-padded hour).
  On read, accept comma OR em-dash as separator.
- Persistence: `~/Library/Application Support/memoViewer/state.json`.

## Adding new `.swift` files to the Xcode target

`project.pbxproj` is fragile. Default flow: create the file on disk, then
drag it into the Xcode navigator (or open the project so Xcode rescans).
Do not hand-edit `project.pbxproj` unless explicitly asked.

## Non-goals (v1)

- Voice ingestion / transcription — openclaw owns this
- Editing archived files
- Tag editing UI (rename / delete / merge)
- Full-text search beyond tag filtering
- Multi-window, iCloud sync, git sync

See SPEC.md §7 (non-goals) and §8 (deferred questions) for the full list.

## Related docs in this repo

- `SPEC.md` — authoritative spec (workflows W1–W7, data model, UI)
- `memo-service-spec.md` — background on openclaw and the memo file format
