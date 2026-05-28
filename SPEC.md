# memoViewer — Specification

A lightweight macOS app for viewing, editing, and approving the memo files
produced by [openclaw](https://example.invalid). memoViewer is *only* a
viewer/editor: ingestion (voice transcription, appending to today's file) is
handled entirely by openclaw.

## 1. Glossary and data model

```
Workspace      = { root : Path,
                   name : String,
                   bookmark : SecurityScopedBookmark }
                 -- a folder that contains, or will contain,
                 -- `memos/` and `memos-archive/` subfolders.

MemoFile       = { workspace : Workspace,
                   date     : Date,                -- from filename
                   status   : Active | Archived,   -- from which folder it's in
                   entries  : [Entry],
                   raw      : String }             -- the underlying markdown

Entry          = { time  : Time,                   -- "HH:MM"
                   topic : String,                 -- "" allowed
                   body  : Markdown,
                   tags  : [Tag] }                 -- parsed from body

Tag            = String                            -- lowercased for indexing,
                                                   -- displayed in original case

Workspaces are persisted across launches. The list of registered workspaces
plus each workspace's security-scoped bookmark lives in
~/Library/Application Support/memoViewer/state.json
```

## 2. Workspace conventions

A workspace is a folder containing two subfolders:

- `memos/` — active memo files, awaiting review.
- `memos-archive/` — approved memo files (read-only in the UI).

When the user registers a folder as a workspace, memoViewer creates
`memos/` and `memos-archive/` if they don't already exist.

Only files matching `YYYY-MM-DD.md` at the *top level* of these two folders
are treated as memo files. Other files (`INDEX.md`, `MEMO-COMMANDS.md`,
`VOICE-MEMOS.md`, `transcribe.sh`, etc.) and other subfolders
(`audio-inbox/`, `audio-archive/`) are ignored by memoViewer; openclaw owns them.

## 3. Memo file format

```
# 2026-05-26

## 7:45, Harlem Chamber Music Society
…body markdown…

## 04:55 — To do by Thursday 5pm
…body markdown…

## 05:01 — Voice Memo
Call Moe's Books in Berkeley to see what's happened with my shipment.
```

The first line is `# YYYY-MM-DD` matching the filename.

Each entry header is `## TIME SEP TOPIC` where:

- `TIME` is `H:MM` or `HH:MM`.
- `SEP` is either a comma `,` or an em-dash `—` (both accepted on read).
- `TOPIC` is any text up to end of line; may be empty (yielding default "Memo").

When memoViewer writes a new entry, it always uses em-dash:
`## HH:MM — Topic`.

### Tag rules

Tags appear inline anywhere in an entry's body (not in the topic line) as
`tag:NAME`, where `NAME` matches `[A-Za-z0-9_-]+` and is terminated by any
character outside that set (whitespace, punctuation, end of line).

Tags are case-insensitive for indexing and grouping; the original case is
preserved for display.

Examples: `tag:scripta`, `tag:Harlem`, `tag:to-do`.

## 4. UI layout

A three-pane layout (`NavigationSplitView`):

```
┌─────────────┬──────────────────┬──────────────────────────────────────┐
│ Workspace   │  File list       │  Editor                              │
│ picker      │   / entry list   │  ┌──────────────────────────────┐   │
│  (dropdown) │                  │  │ Raw markdown │ Rendered      │   │
│             │  Active          │  │              │ preview       │   │
│ Active      │   2026-05-28 •T  │  │              │               │   │
│ Archive     │   2026-05-27     │  │              │               │   │
│ Tags        │   …              │  │              │               │   │
│             │                  │  │              │               │   │
│             │  Archive         │  │              │               │   │
│             │   2026-05-20     │  │              │               │   │
│             │   …              │  │              │               │   │
│             │                  │  │              │               │   │
│             │  Tags            │  │              │               │   │
│             │   #scripta (12)  │  │              │               │   │
│             │   #harlem (3)    │  │              │               │   │
│             │                  │  │              │               │   │
│             │                  │  │              │               │   │
│             │                  │  └──────────────────────────────┘   │
│             │                  │  Toolbar: [New entry] [Approve]      │
│             │                  │           [Toggle preview]           │
└─────────────┴──────────────────┴──────────────────────────────────────┘
```

### Left column (sidebar)

- A workspace dropdown at the top. Selecting a workspace replaces the
  content of the middle column with that workspace's files and tags.
- Sections: **Active**, **Archive**, **Tags**.

### Middle column (browser)

- Files are listed by date, newest first. Today's file is marked `• Today`.
- Clicking **Tags** swaps the file list for a tag list; clicking a tag
  shows a list of *entries* (across active+archive) carrying that tag,
  with workspace and date as a subtitle.
- Clicking an entry in tag view opens the containing file in the editor
  and scrolls to that entry.

### Right column (editor)

- Active files: editable raw markdown with a toggle for split rendered
  preview alongside.
- Archive files: read-only; the raw view becomes a read-only text view,
  preview is unchanged.
- Toolbar contains **New entry**, **Approve** (active files only),
  and a **Toggle preview** control.

### First launch

No workspaces registered. The window shows a centered empty state:
"Add a workspace to get started" with a single large button that
opens an `NSOpenPanel` configured for folder selection.

## 5. Workflows

### W1. Register a workspace

User clicks `+` next to the workspace dropdown (or the empty-state button).
A folder picker (`NSOpenPanel`, `canChooseDirectories = true`) opens.

On selection:

1. memoViewer obtains a security-scoped bookmark to the folder.
2. Creates `memos/` and `memos-archive/` if missing.
3. Appends the workspace to `state.json`.
4. Selects the new workspace.

### W2. View a memo file

User selects a file from the file list. memoViewer reads the file from
disk, parses it into entries, and renders both the raw text and the
parsed preview. Files are watched for external changes (W6).

### W3. Edit a memo file

User edits raw markdown in the editor. Edits are *not* autosaved.
Cmd-S writes the buffer back to disk. The window title shows a modified
indicator until the file is saved.

### W4. Create a new entry

User clicks **New entry**. A sheet appears:

```
┌──────────────────────────────────────────┐
│ New entry                                │
│                                          │
│ Topic: [____________________________]    │
│        (leave blank for "Memo")          │
│                                          │
│            [Cancel]   [Add entry]        │
└──────────────────────────────────────────┘
```

On confirm, memoViewer:

1. Computes today's date and time in the user's local timezone.
2. If today's `YYYY-MM-DD.md` doesn't exist in `memos/`, creates it with
   `# YYYY-MM-DD\n\n` as the header.
3. Appends `\n## HH:MM — <topic-or-Memo>\n\n` to the file.
4. Saves, opens the file (if not already open), scrolls to the new entry,
   places the cursor on the blank line below the header.

If today's file is currently open with unsaved edits, the user is
asked to save or discard first (modal dialog).

### W5. Approve a memo file

User clicks **Approve** in the toolbar (only enabled for active files).
A confirmation dialog: "Approve `2026-05-26.md`? It will be moved to
the archive and become read-only."

On confirm:

1. memoViewer saves any pending edits.
2. Moves the file from `memos/` to `memos-archive/`.
3. Updates the sidebar (file disappears from Active, appears in Archive).
4. The editor reloads the file in read-only mode.

If a same-named file already exists in `memos-archive/` (should be
impossible under normal use), memoViewer refuses with an error
explaining the conflict.

### W6. External changes

The active workspace's `memos/` and `memos-archive/` are watched via
`DispatchSource.makeFileSystemObjectSource` (per file) plus an
`FSEventStreamCreate` watcher (for directory changes).

When the directory contents change (file added/removed/moved by
openclaw), the sidebar refreshes.

When the currently-open file changes on disk:

- If the editor buffer has no unsaved edits: silently reload.
- If it has unsaved edits: show a dialog with two options —
  *Reload from disk (discard my changes)* and
  *Keep my changes (overwrite on next save)*.

### W7. Tag filter

User clicks a tag in the sidebar. The middle column switches to a
flat list of entries (across active + archive of the current workspace)
that carry that tag, sorted by date (newest first), each entry showing
the workspace, date, time, topic, and a body excerpt.

Clicking an entry opens its file and scrolls to that entry. In the
rendered preview, `tag:foo` occurrences are styled as clickable chips;
clicking a chip is equivalent to clicking the tag in the sidebar.

(Implementation note: pre-process the markdown to rewrite `tag:foo`
into `[tag:foo](memoviewer://tag/foo)` before handing to the renderer,
and intercept the link via SwiftUI's link handler.)

## 6. Technical decisions

- **Platform:** macOS 14+, SwiftUI.
- **No third-party dependencies** for v1; prefer Apple frameworks first.
- **Markdown rendering:** `Text(AttributedString(markdown:))` for v1.
  Revisit if rendering quality (tables, code blocks) is insufficient.
- **Text editing:** SwiftUI `TextEditor`. No syntax highlighting in v1.
  Tag highlighting in the *raw* editor is a v2 ambition.
- **File watching:** `DispatchSource` per open file, `FSEventStream` for
  directory-level changes.
- **Persistence:** `~/Library/Application Support/memoViewer/state.json`
  for the workspace list and per-workspace security-scoped bookmarks.
- **Sandbox:** the app should be sandboxed; security-scoped bookmarks
  are needed to retain folder access across launches.
- **File layout:** `Models/`, `Views/`, `Services/` directories under
  the Xcode `memoViewer/` group.

## 7. Non-goals (for v1)

- Voice ingestion, audio playback, transcription — openclaw's job.
- Editing archived files.
- Tag editing UI (rename, delete, merge).
- Search beyond tag filtering.
- Multiple selection or bulk approval.
- Multi-window support (one window, switch workspaces via dropdown).
- Cross-workspace tag indexing.
- Sync to iCloud or git.

## 8. Open / deferred questions

- Should approval canonicalize entry timestamps (zero-pad hours, normalize
  separator) on the way out? — defer to v1.1.
- Should there be a system-wide "Today" shortcut that opens today's
  active file from anywhere? — defer.
- Should tags be displayed as a hierarchy (`tag:project/foo`)? — defer.
- What happens if the user revokes folder access and the bookmark
  becomes stale? — surface a clear error and a "re-register" affordance.
