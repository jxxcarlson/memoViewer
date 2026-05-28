# memoViewer v1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build memoViewer v1 — a lightweight macOS SwiftUI app for viewing, editing, and approving the markdown memo files produced by openclaw — covering workflows W1–W7 from [SPEC.md](./SPEC.md).

**Architecture:** Three-pane `NavigationSplitView` (workspace picker / file or tag list / editor + preview). Pure data layer (`Workspace`, `MemoFile`, `Entry`, `Tag`) with a Markdown parser kept fully unit-testable. Persistence to `~/Library/Application Support/memoViewer/state.json` with security-scoped bookmarks for sandbox compatibility. File watching via `DispatchSource` (per file) + `FSEventStream` (per directory).

**Tech Stack:** Swift 5.x, SwiftUI, macOS 14+, XCTest. Apple frameworks only — no third-party deps. App is sandboxed.

---

## File structure

```
memoViewer/
├── memoViewerApp.swift                ← MODIFY: inject AppState, drop ContentView
├── ContentView.swift                  ← DELETE (replaced by RootView)
├── Models/
│   ├── Workspace.swift                ← Workspace struct + Codable
│   ├── Tag.swift                      ← Tag wrapper (case-insensitive equality)
│   ├── Entry.swift                    ← Entry struct
│   └── MemoFile.swift                 ← MemoFile struct + status enum
├── Services/
│   ├── MemoParser.swift               ← markdown ⇄ [Entry] (pure functions)
│   ├── StateStore.swift               ← state.json read/write + bookmarks
│   ├── WorkspaceLoader.swift          ← enumerate YYYY-MM-DD.md files
│   ├── FileWatcher.swift              ← DispatchSource + FSEventStream
│   └── AppState.swift                 ← top-level ObservableObject
├── Views/
│   ├── RootView.swift                 ← NavigationSplitView container
│   ├── EmptyStateView.swift           ← "Add a workspace" first-launch
│   ├── SidebarView.swift              ← workspace picker + sections
│   ├── FileListView.swift             ← date-sorted file list
│   ├── TagListView.swift              ← tags with counts
│   ├── TagEntriesView.swift           ← entries carrying a tag
│   ├── EditorView.swift               ← raw markdown editor + toolbar
│   ├── PreviewView.swift              ← rendered preview
│   └── NewEntrySheet.swift            ← W4 sheet
└── Assets.xcassets/
memoViewerTests/
├── MemoParserTests.swift
├── WorkspaceTests.swift
├── StateStoreTests.swift
└── Fixtures/
    └── sample-2026-05-26.md
```

---

## Task 0: Add unit-test target + project layout

**Files:**
- Modify: `memoViewer.xcodeproj/project.pbxproj` (via Xcode UI, not by hand)
- Create: `memoViewerTests/` directory (Xcode will scaffold)
- Create: `memoViewer/Models/`, `memoViewer/Services/`, `memoViewer/Views/` groups

- [ ] **Step 1: Add a unit-test target in Xcode**

In Xcode:
1. Open `memoViewer.xcodeproj`.
2. File → New → Target… → **Unit Testing Bundle** → next.
3. Product Name: `memoViewerTests`. Target to be Tested: `memoViewer`. Finish.
4. Confirm a scheme is created and `memoViewerTests/memoViewerTests.swift` exists.

- [ ] **Step 2: Add Models / Services / Views groups**

In Xcode's navigator, right-click the `memoViewer` group → New Group → name them `Models`, `Services`, `Views`. (These become folders on disk too.)

- [ ] **Step 3: Verify build + test pipelines**

Run from terminal:
```bash
xcodebuild -project memoViewer.xcodeproj -scheme memoViewer build
xcodebuild -project memoViewer.xcodeproj -scheme memoViewer test
```
Expected: both succeed (tests run the auto-generated empty `memoViewerTests.swift`).

- [ ] **Step 4: Commit**

```bash
git add memoViewer.xcodeproj memoViewerTests
git commit -m "Add unit-test target and Models/Services/Views groups"
```

---

## Task 1: Tag type (case-insensitive equality)

**Files:**
- Create: `memoViewer/Models/Tag.swift`
- Test: `memoViewerTests/TagTests.swift`

- [ ] **Step 1: Write the failing test**

`memoViewerTests/TagTests.swift`:
```swift
import XCTest
@testable import memoViewer

final class TagTests: XCTestCase {
    func test_equality_isCaseInsensitive() {
        XCTAssertEqual(Tag("Scripta"), Tag("scripta"))
        XCTAssertEqual(Tag("To-Do"), Tag("to-do"))
    }

    func test_hash_isCaseInsensitive() {
        let set: Set<Tag> = [Tag("Foo"), Tag("foo"), Tag("FOO")]
        XCTAssertEqual(set.count, 1)
    }

    func test_display_preservesOriginalCase() {
        XCTAssertEqual(Tag("Harlem").display, "Harlem")
        XCTAssertEqual(Tag("scripta").display, "scripta")
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `xcodebuild -project memoViewer.xcodeproj -scheme memoViewer test -only-testing:memoViewerTests/TagTests`
Expected: FAIL — `Tag` not found.

- [ ] **Step 3: Implement Tag**

`memoViewer/Models/Tag.swift`:
```swift
import Foundation

/// A memo tag. Case-insensitive for equality / hashing,
/// original case preserved for display.
struct Tag: Hashable {
    let display: String
    private let normalized: String

    init(_ value: String) {
        self.display = value
        self.normalized = value.lowercased()
    }

    static func == (lhs: Tag, rhs: Tag) -> Bool {
        lhs.normalized == rhs.normalized
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(normalized)
    }
}
```

In Xcode: drag `Tag.swift` into the `Models` group so it joins the `memoViewer` target.

- [ ] **Step 4: Run test to verify it passes**

Same command. Expected: PASS (3/3).

- [ ] **Step 5: Commit**

```bash
git add memoViewer/Models/Tag.swift memoViewerTests/TagTests.swift memoViewer.xcodeproj
git commit -m "Add Tag model with case-insensitive equality"
```

---

## Task 2: Entry + MemoFile structs

**Files:**
- Create: `memoViewer/Models/Entry.swift`, `memoViewer/Models/MemoFile.swift`
- Test: `memoViewerTests/MemoFileTests.swift`

- [ ] **Step 1: Write the failing test**

`memoViewerTests/MemoFileTests.swift`:
```swift
import XCTest
@testable import memoViewer

final class MemoFileTests: XCTestCase {
    func test_entry_init_storesFields() {
        let e = Entry(time: "07:45",
                      topic: "Harlem Chamber Music Society",
                      body: "some body",
                      tags: [Tag("harlem")])
        XCTAssertEqual(e.time, "07:45")
        XCTAssertEqual(e.topic, "Harlem Chamber Music Society")
        XCTAssertEqual(e.tags, [Tag("harlem")])
    }

    func test_memoFile_status_isActiveOrArchived() {
        XCTAssertEqual(MemoFile.Status.active.rawValue, "active")
        XCTAssertEqual(MemoFile.Status.archived.rawValue, "archived")
    }
}
```

- [ ] **Step 2: Run test, expect FAIL** (types undefined).

- [ ] **Step 3: Implement Entry and MemoFile**

`memoViewer/Models/Entry.swift`:
```swift
import Foundation

struct Entry: Identifiable, Equatable {
    let id = UUID()
    let time: String       // "HH:MM"
    let topic: String      // "" allowed; UI substitutes "Memo"
    let body: String       // markdown
    let tags: [Tag]

    static func == (lhs: Entry, rhs: Entry) -> Bool {
        lhs.time == rhs.time && lhs.topic == rhs.topic &&
        lhs.body == rhs.body && lhs.tags == rhs.tags
    }
}
```

`memoViewer/Models/MemoFile.swift`:
```swift
import Foundation

struct MemoFile: Identifiable {
    enum Status: String { case active, archived }

    var id: URL { url }
    let url: URL
    let date: String        // "YYYY-MM-DD" parsed from filename
    let status: Status
    let entries: [Entry]
    let raw: String
}
```

Add both files to the `Models` group in Xcode.

- [ ] **Step 4: Run tests, expect PASS** (2/2).

- [ ] **Step 5: Commit**

```bash
git add memoViewer/Models/Entry.swift memoViewer/Models/MemoFile.swift \
        memoViewerTests/MemoFileTests.swift memoViewer.xcodeproj
git commit -m "Add Entry and MemoFile models"
```

---

## Task 3: Memo parser

**Files:**
- Create: `memoViewer/Services/MemoParser.swift`
- Test: `memoViewerTests/MemoParserTests.swift`
- Test fixture: `memoViewerTests/Fixtures/sample-2026-05-26.md`

Spec reference: SPEC.md §3 (memo file format) and the tag rules within.

- [ ] **Step 1: Add the fixture file**

`memoViewerTests/Fixtures/sample-2026-05-26.md`:
```
# 2026-05-26

## 7:45, Harlem Chamber Music Society
Some ideas re purpose, activities. tag:Harlem

## 04:55 — To do by Thursday 5pm
- Call Moe's Books. tag:to-do
- tag:scripta notes

## 05:01 — Voice Memo
Call Moe's Books in Berkeley.
```

In Xcode: drag the `Fixtures` folder into `memoViewerTests` and choose "Create folder references" (blue folder) so it's copied to the test bundle.

- [ ] **Step 2: Write the failing tests**

`memoViewerTests/MemoParserTests.swift`:
```swift
import XCTest
@testable import memoViewer

final class MemoParserTests: XCTestCase {
    private func loadFixture(_ name: String) throws -> String {
        let url = Bundle(for: type(of: self))
            .url(forResource: name, withExtension: "md", subdirectory: "Fixtures")!
        return try String(contentsOf: url, encoding: .utf8)
    }

    func test_parse_splitsEntries() throws {
        let raw = try loadFixture("sample-2026-05-26")
        let entries = MemoParser.parse(raw)
        XCTAssertEqual(entries.count, 3)
    }

    func test_parse_normalizesTime() throws {
        let raw = try loadFixture("sample-2026-05-26")
        let entries = MemoParser.parse(raw)
        XCTAssertEqual(entries[0].time, "07:45")     // zero-padded
        XCTAssertEqual(entries[1].time, "04:55")
        XCTAssertEqual(entries[2].time, "05:01")
    }

    func test_parse_acceptsCommaAndEmDashSeparators() throws {
        let raw = try loadFixture("sample-2026-05-26")
        let entries = MemoParser.parse(raw)
        XCTAssertEqual(entries[0].topic, "Harlem Chamber Music Society")
        XCTAssertEqual(entries[1].topic, "To do by Thursday 5pm")
    }

    func test_parse_extractsTags() throws {
        let raw = try loadFixture("sample-2026-05-26")
        let entries = MemoParser.parse(raw)
        XCTAssertEqual(entries[0].tags, [Tag("Harlem")])
        XCTAssertEqual(entries[1].tags, [Tag("to-do"), Tag("scripta")])
        XCTAssertEqual(entries[2].tags, [])
    }

    func test_parse_emptyTopicAllowed() {
        let raw = "# 2026-05-26\n\n## 09:00\nbody\n"
        let entries = MemoParser.parse(raw)
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].topic, "")
    }

    func test_renderNewEntryHeader_usesEmDashAndZeroPadHour() {
        XCTAssertEqual(MemoParser.renderHeader(time: "07:45", topic: "Foo"),
                       "## 07:45 — Foo")
        XCTAssertEqual(MemoParser.renderHeader(time: "09:00", topic: ""),
                       "## 09:00 — Memo")
    }
}
```

- [ ] **Step 3: Run tests, expect FAIL** (MemoParser undefined).

- [ ] **Step 4: Implement MemoParser**

`memoViewer/Services/MemoParser.swift`:
```swift
import Foundation

enum MemoParser {
    /// Parse a full memo-file's text into entries.
    /// Entry headers: `## H:MM SEP TOPIC?` where SEP ∈ {",", "—"}.
    static func parse(_ raw: String) -> [Entry] {
        let lines = raw.components(separatedBy: "\n")
        var entries: [Entry] = []
        var current: (time: String, topic: String, body: [String])? = nil

        func flush() {
            guard let c = current else { return }
            let body = c.body.joined(separator: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            entries.append(Entry(time: c.time,
                                 topic: c.topic,
                                 body: body,
                                 tags: extractTags(from: body)))
        }

        for line in lines {
            if let (t, topic) = parseHeader(line) {
                flush()
                current = (t, topic, [])
            } else if current != nil {
                current!.body.append(line)
            }
        }
        flush()
        return entries
    }

    /// Build the canonical entry header for writes: `## HH:MM — Topic`.
    /// Empty topic becomes "Memo".
    static func renderHeader(time: String, topic: String) -> String {
        let t = topic.trimmingCharacters(in: .whitespaces)
        return "## \(time) — \(t.isEmpty ? "Memo" : t)"
    }

    // MARK: - private

    private static let headerRE = try! NSRegularExpression(
        pattern: #"^##\s+(\d{1,2}):(\d{2})\s*(?:([,—])\s*(.*))?$"#
    )

    private static func parseHeader(_ line: String) -> (String, String)? {
        let range = NSRange(line.startIndex..., in: line)
        guard let m = headerRE.firstMatch(in: line, range: range) else { return nil }
        let hh = (line as NSString).substring(with: m.range(at: 1))
        let mm = (line as NSString).substring(with: m.range(at: 2))
        let topic: String = {
            guard m.range(at: 4).location != NSNotFound else { return "" }
            return (line as NSString).substring(with: m.range(at: 4))
                .trimmingCharacters(in: .whitespaces)
        }()
        let padded = String(format: "%02d:%@", Int(hh) ?? 0, mm)
        return (padded, topic)
    }

    private static let tagRE = try! NSRegularExpression(
        pattern: #"tag:([A-Za-z0-9_-]+)"#
    )

    private static func extractTags(from body: String) -> [Tag] {
        let range = NSRange(body.startIndex..., in: body)
        let matches = tagRE.matches(in: body, range: range)
        var seen = Set<Tag>()
        var ordered: [Tag] = []
        for m in matches {
            let name = (body as NSString).substring(with: m.range(at: 1))
            let tag = Tag(name)
            if !seen.contains(tag) {
                seen.insert(tag)
                ordered.append(tag)
            }
        }
        return ordered
    }
}
```

Add to `Services` group in Xcode.

- [ ] **Step 5: Run tests, expect PASS** (6/6).

- [ ] **Step 6: Commit**

```bash
git add memoViewer/Services/MemoParser.swift memoViewerTests/MemoParserTests.swift \
        memoViewerTests/Fixtures memoViewer.xcodeproj
git commit -m "Add MemoParser: split entries, normalize time, extract tags"
```

---

## Task 4: Workspace model + state persistence

**Files:**
- Create: `memoViewer/Models/Workspace.swift`, `memoViewer/Services/StateStore.swift`
- Test: `memoViewerTests/StateStoreTests.swift`

Spec reference: SPEC.md §1 (Workspace fields), §6 (Persistence).

- [ ] **Step 1: Write the failing test**

`memoViewerTests/StateStoreTests.swift`:
```swift
import XCTest
@testable import memoViewer

final class StateStoreTests: XCTestCase {
    func tempStateFile() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("memoViewer-state-\(UUID().uuidString).json")
    }

    func test_roundTrip_workspaces() throws {
        let url = tempStateFile()
        let store = StateStore(fileURL: url)
        let ws = Workspace(name: "Notes",
                           rootPath: "/tmp/notes",
                           bookmark: Data([1,2,3]))
        try store.save([ws])

        let loaded = try store.load()
        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded.first?.name, "Notes")
        XCTAssertEqual(loaded.first?.rootPath, "/tmp/notes")
        XCTAssertEqual(loaded.first?.bookmark, Data([1,2,3]))
    }

    func test_load_returnsEmptyOnMissingFile() throws {
        let store = StateStore(fileURL: tempStateFile())
        XCTAssertEqual(try store.load(), [])
    }
}
```

- [ ] **Step 2: Run test, expect FAIL.**

- [ ] **Step 3: Implement Workspace + StateStore**

`memoViewer/Models/Workspace.swift`:
```swift
import Foundation

struct Workspace: Codable, Identifiable, Equatable {
    var id: String { rootPath }
    let name: String
    let rootPath: String       // display-only; bookmark is the real handle
    let bookmark: Data         // security-scoped bookmark
}
```

`memoViewer/Services/StateStore.swift`:
```swift
import Foundation

final class StateStore {
    private let fileURL: URL

    init(fileURL: URL = StateStore.defaultURL()) {
        self.fileURL = fileURL
    }

    static func defaultURL() -> URL {
        let appSupport = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = appSupport.appendingPathComponent("memoViewer", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("state.json")
    }

    func load() throws -> [Workspace] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder().decode([Workspace].self, from: data)
    }

    func save(_ workspaces: [Workspace]) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(workspaces)
        try data.write(to: fileURL, options: .atomic)
    }
}
```

- [ ] **Step 4: Run tests, expect PASS** (2/2).

- [ ] **Step 5: Commit**

```bash
git add memoViewer/Models/Workspace.swift memoViewer/Services/StateStore.swift \
        memoViewerTests/StateStoreTests.swift memoViewer.xcodeproj
git commit -m "Add Workspace model and StateStore JSON persistence"
```

---

## Task 5: WorkspaceLoader — enumerate memo files

**Files:**
- Create: `memoViewer/Services/WorkspaceLoader.swift`
- Test: `memoViewerTests/WorkspaceLoaderTests.swift`

Spec reference: SPEC.md §2 (only `YYYY-MM-DD.md` at top level of `memos/` and `memos-archive/`).

- [ ] **Step 1: Write the failing test**

`memoViewerTests/WorkspaceLoaderTests.swift`:
```swift
import XCTest
@testable import memoViewer

final class WorkspaceLoaderTests: XCTestCase {
    func makeTempWorkspace() throws -> URL {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("ws-\(UUID().uuidString)")
        let fm = FileManager.default
        try fm.createDirectory(at: root.appendingPathComponent("memos"),
                               withIntermediateDirectories: true)
        try fm.createDirectory(at: root.appendingPathComponent("memos-archive"),
                               withIntermediateDirectories: true)
        return root
    }

    func write(_ name: String, in dir: URL) throws {
        try "# placeholder\n".write(
            to: dir.appendingPathComponent(name),
            atomically: true, encoding: .utf8)
    }

    func test_loader_findsOnlyDatedMarkdown() throws {
        let root = try makeTempWorkspace()
        let memos = root.appendingPathComponent("memos")
        let archive = root.appendingPathComponent("memos-archive")
        try write("2026-05-26.md", in: memos)
        try write("2026-05-27.md", in: memos)
        try write("INDEX.md", in: memos)
        try write("VOICE-MEMOS.md", in: memos)
        try write("2026-05-20.md", in: archive)

        let result = WorkspaceLoader.enumerate(workspaceRoot: root)
        XCTAssertEqual(result.active.count, 2)
        XCTAssertEqual(result.archived.count, 1)
        XCTAssertEqual(result.active.map(\.lastPathComponent).sorted(),
                       ["2026-05-26.md", "2026-05-27.md"])
    }

    func test_loader_ignoresSubdirectories() throws {
        let root = try makeTempWorkspace()
        let memos = root.appendingPathComponent("memos")
        try FileManager.default.createDirectory(
            at: memos.appendingPathComponent("audio-inbox"),
            withIntermediateDirectories: true)
        try write("2026-05-26.md", in: memos)
        let result = WorkspaceLoader.enumerate(workspaceRoot: root)
        XCTAssertEqual(result.active.count, 1)
    }
}
```

- [ ] **Step 2: Run, expect FAIL.**

- [ ] **Step 3: Implement WorkspaceLoader**

`memoViewer/Services/WorkspaceLoader.swift`:
```swift
import Foundation

enum WorkspaceLoader {
    struct Listing {
        let active: [URL]      // sorted newest-first
        let archived: [URL]
    }

    private static let dateRE = try! NSRegularExpression(
        pattern: #"^\d{4}-\d{2}-\d{2}\.md$"#
    )

    static func enumerate(workspaceRoot: URL) -> Listing {
        Listing(active: list(workspaceRoot.appendingPathComponent("memos")),
                archived: list(workspaceRoot.appendingPathComponent("memos-archive")))
    }

    private static func list(_ dir: URL) -> [URL] {
        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles, .skipsSubdirectoryDescendants])
        else { return [] }

        return contents
            .filter { url in
                (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == false
            }
            .filter { url in
                let name = url.lastPathComponent
                let r = NSRange(name.startIndex..., in: name)
                return dateRE.firstMatch(in: name, range: r) != nil
            }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }
}
```

- [ ] **Step 4: Run tests, expect PASS.**

- [ ] **Step 5: Commit**

```bash
git add memoViewer/Services/WorkspaceLoader.swift \
        memoViewerTests/WorkspaceLoaderTests.swift memoViewer.xcodeproj
git commit -m "Add WorkspaceLoader: enumerate dated memo files"
```

---

## Task 6: AppState (top-level ObservableObject)

**Files:**
- Create: `memoViewer/Services/AppState.swift`

This is the central observable model the views bind to. Not heavily tested directly — UI tests cover it through the views in later tasks.

- [ ] **Step 1: Implement AppState**

`memoViewer/Services/AppState.swift`:
```swift
import Foundation
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    @Published var workspaces: [Workspace] = []
    @Published var selectedWorkspaceID: String? = nil
    @Published var sidebarSection: SidebarSection = .active
    @Published var selectedFile: URL? = nil
    @Published var selectedTag: Tag? = nil
    @Published var editorBuffer: String = ""
    @Published var hasUnsavedChanges: Bool = false

    enum SidebarSection: Hashable { case active, archived, tags }

    private let store: StateStore

    init(store: StateStore = StateStore()) {
        self.store = store
        if let loaded = try? store.load() {
            self.workspaces = loaded
            self.selectedWorkspaceID = loaded.first?.id
        }
    }

    var selectedWorkspace: Workspace? {
        workspaces.first { $0.id == selectedWorkspaceID }
    }

    func addWorkspace(_ ws: Workspace) {
        workspaces.append(ws)
        selectedWorkspaceID = ws.id
        try? store.save(workspaces)
    }
}
```

- [ ] **Step 2: Build to verify it compiles**

Run: `xcodebuild -project memoViewer.xcodeproj -scheme memoViewer build`
Expected: build succeeds.

- [ ] **Step 3: Commit**

```bash
git add memoViewer/Services/AppState.swift memoViewer.xcodeproj
git commit -m "Add AppState ObservableObject"
```

---

## Task 7: RootView shell + EmptyStateView (W1 wiring stub)

**Files:**
- Modify: `memoViewer/memoViewerApp.swift`
- Delete: `memoViewer/ContentView.swift`
- Create: `memoViewer/Views/RootView.swift`, `memoViewer/Views/EmptyStateView.swift`

- [ ] **Step 1: Replace memoViewerApp body**

`memoViewer/memoViewerApp.swift`:
```swift
import SwiftUI

@main
struct memoViewerApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(state)
                .frame(minWidth: 900, minHeight: 600)
        }
    }
}
```

- [ ] **Step 2: Delete ContentView.swift**

```bash
rm memoViewer/ContentView.swift
```
In Xcode, also remove the reference from the project (red → Remove Reference).

- [ ] **Step 3: Add RootView and EmptyStateView (placeholder body)**

`memoViewer/Views/RootView.swift`:
```swift
import SwiftUI

struct RootView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        if state.workspaces.isEmpty {
            EmptyStateView()
        } else {
            NavigationSplitView {
                Text("Sidebar")           // Task 8 fills in
            } content: {
                Text("File list")         // Task 8 fills in
            } detail: {
                Text("Editor")            // Task 9 fills in
            }
        }
    }
}
```

`memoViewer/Views/EmptyStateView.swift`:
```swift
import SwiftUI
import AppKit

struct EmptyStateView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "folder.badge.plus")
                .font(.system(size: 64))
                .foregroundStyle(.tertiary)
            Text("Add a workspace to get started")
                .font(.title2)
            Button("Choose folder…", action: pickFolder)
                .controlSize(.large)
        }
        .padding(40)
    }

    private func pickFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let bookmark = try url.bookmarkData(
                options: .withSecurityScope,
                includingResourceValuesForKeys: nil,
                relativeTo: nil)
            // Ensure memos/ and memos-archive/ exist.
            try FileManager.default.createDirectory(
                at: url.appendingPathComponent("memos"),
                withIntermediateDirectories: true)
            try FileManager.default.createDirectory(
                at: url.appendingPathComponent("memos-archive"),
                withIntermediateDirectories: true)
            let ws = Workspace(name: url.lastPathComponent,
                               rootPath: url.path,
                               bookmark: bookmark)
            state.addWorkspace(ws)
        } catch {
            NSApp.presentError(error)
        }
    }
}
```

- [ ] **Step 4: Build and run**

Run: `xcodebuild -project memoViewer.xcodeproj -scheme memoViewer build`
Then ⌘R from Xcode and verify the empty-state UI shows, and clicking the button opens a folder picker.

- [ ] **Step 5: Commit**

```bash
git add memoViewer/memoViewerApp.swift memoViewer/Views/RootView.swift \
        memoViewer/Views/EmptyStateView.swift memoViewer.xcodeproj
git rm memoViewer/ContentView.swift
git commit -m "Wire RootView + EmptyStateView (W1 folder picker)"
```

---

## Task 8: Sidebar + file list (W2)

**Files:**
- Create: `memoViewer/Views/SidebarView.swift`, `memoViewer/Views/FileListView.swift`
- Modify: `memoViewer/Views/RootView.swift`

- [ ] **Step 1: Add SidebarView**

`memoViewer/Views/SidebarView.swift`:
```swift
import SwiftUI

struct SidebarView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading) {
            Picker("Workspace", selection: $state.selectedWorkspaceID) {
                ForEach(state.workspaces) { ws in
                    Text(ws.name).tag(Optional(ws.id))
                }
            }
            .padding(.horizontal)

            List(selection: $state.sidebarSection) {
                Label("Active",   systemImage: "tray.full").tag(AppState.SidebarSection.active)
                Label("Archive",  systemImage: "tray").tag(AppState.SidebarSection.archived)
                Label("Tags",     systemImage: "tag").tag(AppState.SidebarSection.tags)
            }
        }
    }
}
```

- [ ] **Step 2: Add FileListView**

`memoViewer/Views/FileListView.swift`:
```swift
import SwiftUI

struct FileListView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        if let ws = state.selectedWorkspace {
            let listing = WorkspaceLoader.enumerate(
                workspaceRoot: URL(fileURLWithPath: ws.rootPath))
            let files: [URL] = {
                switch state.sidebarSection {
                case .active:   return listing.active
                case .archived: return listing.archived
                case .tags:     return []
                }
            }()
            List(files, id: \.self, selection: $state.selectedFile) { url in
                HStack {
                    Text(url.deletingPathExtension().lastPathComponent)
                    if isToday(url) {
                        Text("• Today").foregroundStyle(.secondary)
                    }
                }
            }
        } else {
            Text("No workspace").foregroundStyle(.secondary)
        }
    }

    private func isToday(_ url: URL) -> Bool {
        let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
        return url.deletingPathExtension().lastPathComponent == df.string(from: Date())
    }
}
```

- [ ] **Step 3: Wire into RootView**

Replace the three placeholder `Text` lines in `RootView.swift` with `SidebarView()`, `FileListView()`, and leave `Text("Editor")` in detail for now.

- [ ] **Step 4: Build, run, verify**

Pick a workspace; confirm Active/Archive sections switch the file list, today's file is marked.

- [ ] **Step 5: Commit**

```bash
git add memoViewer/Views/SidebarView.swift memoViewer/Views/FileListView.swift \
        memoViewer/Views/RootView.swift memoViewer.xcodeproj
git commit -m "Add SidebarView and FileListView (W2 browsing)"
```

---

## Task 9: Editor + save (W3)

**Files:**
- Create: `memoViewer/Views/EditorView.swift`
- Modify: `memoViewer/Views/RootView.swift`, `memoViewer/Services/AppState.swift`

Spec reference: W3 — Cmd-S to save, modified indicator until saved, no autosave.

- [ ] **Step 1: Add load/save helpers to AppState**

In `memoViewer/Services/AppState.swift` add:
```swift
func loadFile(_ url: URL) {
    do {
        let text = try String(contentsOf: url, encoding: .utf8)
        editorBuffer = text
        selectedFile = url
        hasUnsavedChanges = false
    } catch {
        NSApp.presentError(error)
    }
}

func saveFile() {
    guard let url = selectedFile else { return }
    do {
        try editorBuffer.write(to: url, atomically: true, encoding: .utf8)
        hasUnsavedChanges = false
    } catch {
        NSApp.presentError(error)
    }
}
```

- [ ] **Step 2: Add EditorView**

`memoViewer/Views/EditorView.swift`:
```swift
import SwiftUI

struct EditorView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Group {
            if let url = state.selectedFile {
                TextEditor(text: Binding(
                    get: { state.editorBuffer },
                    set: { newValue in
                        state.editorBuffer = newValue
                        state.hasUnsavedChanges = true
                    }
                ))
                .font(.system(.body, design: .monospaced))
                .disabled(isArchived(url))
                .toolbar { toolbar(for: url) }
                .navigationTitle(titleFor(url))
            } else {
                Text("Select a file").foregroundStyle(.secondary)
            }
        }
    }

    private func isArchived(_ url: URL) -> Bool {
        url.deletingLastPathComponent().lastPathComponent == "memos-archive"
    }

    private func titleFor(_ url: URL) -> String {
        let base = url.deletingPathExtension().lastPathComponent
        return state.hasUnsavedChanges ? "• \(base)" : base
    }

    @ToolbarContentBuilder
    private func toolbar(for url: URL) -> some ToolbarContent {
        ToolbarItem {
            Button("Save") { state.saveFile() }
                .keyboardShortcut("s", modifiers: .command)
                .disabled(!state.hasUnsavedChanges || isArchived(url))
        }
    }
}
```

- [ ] **Step 3: Load file on selection**

In `RootView.swift` add `.onChange(of: state.selectedFile)` that calls `state.loadFile(url)` when a non-nil URL is set. Replace the `Text("Editor")` detail with `EditorView()`.

```swift
// RootView body (detail closure):
EditorView()
    .onChange(of: state.selectedFile) { _, newValue in
        if let url = newValue { state.loadFile(url) }
    }
```

- [ ] **Step 4: Build, run, verify**

Open an active file, type, observe modified dot in title, ⌘S, observe dot clears. Open an archive file, observe disabled editor and save button.

- [ ] **Step 5: Commit**

```bash
git add memoViewer/Views/EditorView.swift memoViewer/Services/AppState.swift \
        memoViewer/Views/RootView.swift memoViewer.xcodeproj
git commit -m "Add EditorView with Cmd-S save (W3)"
```

---

## Task 10: Rendered preview pane

**Files:**
- Create: `memoViewer/Views/PreviewView.swift`
- Modify: `memoViewer/Views/EditorView.swift`, `memoViewer/Services/AppState.swift`

- [ ] **Step 1: Add `showPreview` to AppState**

Add to `AppState`:
```swift
@Published var showPreview: Bool = true
```

- [ ] **Step 2: Add PreviewView**

`memoViewer/Views/PreviewView.swift`:
```swift
import SwiftUI

struct PreviewView: View {
    let raw: String

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(blocks(raw), id: \.self) { block in
                    if let attr = try? AttributedString(
                        markdown: block,
                        options: .init(interpretedSyntax: .full)) {
                        Text(attr).textSelection(.enabled)
                    } else {
                        Text(block)
                    }
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Split on blank lines for paragraph-level rendering.
    private func blocks(_ s: String) -> [String] {
        s.components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}
```

- [ ] **Step 3: Split layout in EditorView**

Wrap the `TextEditor` in an `HSplitView` (AppKit; available via `import AppKit`) — or use a SwiftUI `HStack` + `Divider` — and conditionally show `PreviewView`:

```swift
HStack(spacing: 0) {
    TextEditor(text: ...)
    if state.showPreview {
        Divider()
        PreviewView(raw: state.editorBuffer)
    }
}
```

Add a toolbar toggle:
```swift
ToolbarItem {
    Toggle(isOn: $state.showPreview) {
        Image(systemName: "sidebar.right")
    }
}
```

- [ ] **Step 4: Build, run, verify**

Type in editor, observe live preview. Toggle preview off/on.

- [ ] **Step 5: Commit**

```bash
git add memoViewer/Views/PreviewView.swift memoViewer/Views/EditorView.swift \
        memoViewer/Services/AppState.swift memoViewer.xcodeproj
git commit -m "Add PreviewView with split-pane toggle"
```

---

## Task 11: New entry (W4)

**Files:**
- Create: `memoViewer/Views/NewEntrySheet.swift`
- Modify: `memoViewer/Services/AppState.swift`, `memoViewer/Views/EditorView.swift`

- [ ] **Step 1: Add `appendNewEntry` to AppState**

```swift
func appendNewEntry(topic: String) {
    guard let ws = selectedWorkspace else { return }
    let root = URL(fileURLWithPath: ws.rootPath)
    let memos = root.appendingPathComponent("memos")
    let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
    let tf = DateFormatter(); tf.dateFormat = "HH:mm"
    let now = Date()
    let fileURL = memos.appendingPathComponent("\(df.string(from: now)).md")

    var contents = (try? String(contentsOf: fileURL, encoding: .utf8))
        ?? "# \(df.string(from: now))\n\n"
    let header = MemoParser.renderHeader(time: tf.string(from: now), topic: topic)
    if !contents.hasSuffix("\n") { contents += "\n" }
    contents += "\n\(header)\n\n"

    do {
        try contents.write(to: fileURL, atomically: true, encoding: .utf8)
        loadFile(fileURL)
        sidebarSection = .active
    } catch {
        NSApp.presentError(error)
    }
}
```

- [ ] **Step 2: Add NewEntrySheet**

`memoViewer/Views/NewEntrySheet.swift`:
```swift
import SwiftUI

struct NewEntrySheet: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var state: AppState
    @State private var topic: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New entry").font(.title2)
            TextField("Topic (leave blank for \"Memo\")", text: $topic)
                .textFieldStyle(.roundedBorder)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Add entry") {
                    state.appendNewEntry(topic: topic)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 400)
    }
}
```

- [ ] **Step 3: Add a New-entry toolbar button + sheet binding in EditorView**

Add `@State private var showNewEntry = false` and:
```swift
ToolbarItem {
    Button("New entry") { showNewEntry = true }
}
```
plus `.sheet(isPresented: $showNewEntry) { NewEntrySheet() }`.

Before showing the sheet, if `state.hasUnsavedChanges` is true, prompt the user via `NSAlert` to save or discard (spec W4).

- [ ] **Step 4: Build, run, verify**

Click New entry, enter a topic, observe today's file open with the cursor on the new entry's blank line below the header.

- [ ] **Step 5: Commit**

```bash
git add memoViewer/Views/NewEntrySheet.swift memoViewer/Services/AppState.swift \
        memoViewer/Views/EditorView.swift memoViewer.xcodeproj
git commit -m "Add New entry sheet and append workflow (W4)"
```

---

## Task 12: Approve (W5)

**Files:**
- Modify: `memoViewer/Services/AppState.swift`, `memoViewer/Views/EditorView.swift`

- [ ] **Step 1: Add `approveCurrentFile` to AppState**

```swift
func approveCurrentFile() {
    guard let url = selectedFile,
          let ws  = selectedWorkspace,
          url.deletingLastPathComponent().lastPathComponent == "memos"
    else { return }

    // Save pending edits first.
    if hasUnsavedChanges { saveFile() }

    let dest = URL(fileURLWithPath: ws.rootPath)
        .appendingPathComponent("memos-archive")
        .appendingPathComponent(url.lastPathComponent)

    if FileManager.default.fileExists(atPath: dest.path) {
        let alert = NSAlert()
        alert.messageText = "Cannot approve: a file with the same name " +
            "already exists in memos-archive."
        alert.runModal()
        return
    }

    do {
        try FileManager.default.moveItem(at: url, to: dest)
        loadFile(dest)
        sidebarSection = .archived
    } catch {
        NSApp.presentError(error)
    }
}
```

- [ ] **Step 2: Add Approve toolbar button**

In `EditorView` toolbar, add:
```swift
ToolbarItem {
    Button("Approve") {
        let alert = NSAlert()
        alert.messageText = "Approve \(state.selectedFile?.lastPathComponent ?? "")? " +
            "It will be moved to the archive and become read-only."
        alert.addButton(withTitle: "Approve")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn {
            state.approveCurrentFile()
        }
    }
    .disabled(state.selectedFile.map { $0.deletingLastPathComponent().lastPathComponent != "memos" } ?? true)
}
```

- [ ] **Step 3: Build, run, verify**

Approve an active file → confirmation dialog → file disappears from Active, appears in Archive, editor becomes read-only.

- [ ] **Step 4: Commit**

```bash
git add memoViewer/Services/AppState.swift memoViewer/Views/EditorView.swift \
        memoViewer.xcodeproj
git commit -m "Add Approve workflow (W5)"
```

---

## Task 13: File watching (W6)

**Files:**
- Create: `memoViewer/Services/FileWatcher.swift`
- Modify: `memoViewer/Services/AppState.swift`, `memoViewer/Views/RootView.swift`

Spec reference: W6 — DispatchSource per file, FSEventStream per directory; prompt user when external change collides with unsaved edits.

- [ ] **Step 1: Implement FileWatcher**

`memoViewer/Services/FileWatcher.swift`:
```swift
import Foundation

final class FileWatcher {
    private var sources: [DispatchSourceFileSystemObject] = []
    private var fsEventStream: FSEventStreamRef?

    func watchFile(_ url: URL, onChange: @escaping () -> Void) {
        let fd = open(url.path, O_EVTONLY)
        guard fd != -1 else { return }
        let src = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .delete, .rename],
            queue: .main)
        src.setEventHandler(handler: onChange)
        src.setCancelHandler { close(fd) }
        src.resume()
        sources.append(src)
    }

    func watchDirectories(_ paths: [String], onChange: @escaping () -> Void) {
        stopDirectoryWatch()
        let callback: FSEventStreamCallback = { _, info, _, _, _, _ in
            guard let info = info else { return }
            let handler = Unmanaged<Handler>.fromOpaque(info).takeUnretainedValue()
            DispatchQueue.main.async { handler.fn() }
        }
        let handler = Handler(fn: onChange)
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passRetained(handler).toOpaque(),
            retain: nil, release: nil, copyDescription: nil)

        let stream = FSEventStreamCreate(
            nil, callback, &context,
            paths as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            1.0,
            UInt32(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagNoDefer))
        guard let stream else { return }
        FSEventStreamSetDispatchQueue(stream, .main)
        FSEventStreamStart(stream)
        fsEventStream = stream
    }

    func stopAll() {
        for s in sources { s.cancel() }
        sources.removeAll()
        stopDirectoryWatch()
    }

    private func stopDirectoryWatch() {
        if let s = fsEventStream {
            FSEventStreamStop(s); FSEventStreamInvalidate(s); FSEventStreamRelease(s)
            fsEventStream = nil
        }
    }

    private final class Handler { let fn: () -> Void; init(fn: @escaping () -> Void) { self.fn = fn } }
}
```

- [ ] **Step 2: Wire into AppState**

In `AppState`:
```swift
private let watcher = FileWatcher()

func startWatchingCurrentWorkspace() {
    guard let ws = selectedWorkspace else { return }
    let root = URL(fileURLWithPath: ws.rootPath)
    watcher.stopAll()
    watcher.watchDirectories([
        root.appendingPathComponent("memos").path,
        root.appendingPathComponent("memos-archive").path
    ]) { [weak self] in
        self?.objectWillChange.send()    // FileListView re-reads on next render
    }
    if let url = selectedFile {
        watcher.watchFile(url) { [weak self] in
            self?.handleExternalChange()
        }
    }
}

private func handleExternalChange() {
    guard let url = selectedFile else { return }
    if !hasUnsavedChanges {
        loadFile(url)
        return
    }
    let alert = NSAlert()
    alert.messageText = "\(url.lastPathComponent) changed on disk."
    alert.informativeText = "You have unsaved changes."
    alert.addButton(withTitle: "Reload from disk (discard my changes)")
    alert.addButton(withTitle: "Keep my changes (overwrite on save)")
    if alert.runModal() == .alertFirstButtonReturn { loadFile(url) }
}
```

Call `startWatchingCurrentWorkspace()` from `addWorkspace`, after `loadFile`, and on `selectedWorkspaceID` change.

- [ ] **Step 3: Build, run, verify**

Open a workspace, edit a memo file externally (e.g. `echo "\n## 12:34 — Test\nhi" >> path/to/2026-05-28.md`), confirm the editor reloads (or prompts if there are unsaved edits).

- [ ] **Step 4: Commit**

```bash
git add memoViewer/Services/FileWatcher.swift memoViewer/Services/AppState.swift \
        memoViewer.xcodeproj
git commit -m "Add FileWatcher and external-change handling (W6)"
```

---

## Task 14: Tag filter (W7)

**Files:**
- Create: `memoViewer/Views/TagListView.swift`, `memoViewer/Views/TagEntriesView.swift`
- Modify: `memoViewer/Views/RootView.swift`, `memoViewer/Views/FileListView.swift`, `memoViewer/Views/PreviewView.swift`

Spec reference: W7 — flat tag list with counts, entries-by-tag list, clickable `tag:foo` chips in preview.

- [ ] **Step 1: Compute tag index helper**

Add to `WorkspaceLoader.swift`:
```swift
struct TaggedEntry: Identifiable {
    let id = UUID()
    let file: URL
    let date: String
    let entry: Entry
}

static func tagIndex(workspaceRoot: URL) -> (counts: [Tag: Int],
                                              entries: [Tag: [TaggedEntry]]) {
    let listing = enumerate(workspaceRoot: workspaceRoot)
    var counts: [Tag: Int] = [:]
    var entries: [Tag: [TaggedEntry]] = [:]
    for url in listing.active + listing.archived {
        guard let raw = try? String(contentsOf: url, encoding: .utf8) else { continue }
        let date = url.deletingPathExtension().lastPathComponent
        for e in MemoParser.parse(raw) {
            for t in e.tags {
                counts[t, default: 0] += 1
                entries[t, default: []].append(TaggedEntry(file: url, date: date, entry: e))
            }
        }
    }
    return (counts, entries)
}
```

Test it: add a unit test that builds a fake workspace with two dated `.md` files and asserts counts.

- [ ] **Step 2: Add TagListView**

`memoViewer/Views/TagListView.swift`:
```swift
import SwiftUI

struct TagListView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        if let ws = state.selectedWorkspace {
            let index = WorkspaceLoader.tagIndex(
                workspaceRoot: URL(fileURLWithPath: ws.rootPath))
            let sorted = index.counts.sorted { $0.value > $1.value }
            List(sorted, id: \.key, selection: $state.selectedTag) { (tag, count) in
                HStack {
                    Text("#\(tag.display)")
                    Spacer()
                    Text("\(count)").foregroundStyle(.secondary)
                }.tag(Optional(tag))
            }
        }
    }
}
```

- [ ] **Step 3: Add TagEntriesView**

`memoViewer/Views/TagEntriesView.swift`:
```swift
import SwiftUI

struct TagEntriesView: View {
    @EnvironmentObject var state: AppState
    let tag: Tag

    var body: some View {
        if let ws = state.selectedWorkspace {
            let idx = WorkspaceLoader.tagIndex(
                workspaceRoot: URL(fileURLWithPath: ws.rootPath))
            let hits = (idx.entries[tag] ?? [])
                .sorted { $0.date > $1.date }
            List(hits) { hit in
                Button {
                    state.loadFile(hit.file)
                } label: {
                    VStack(alignment: .leading) {
                        Text("\(hit.date) \(hit.entry.time) — \(hit.entry.topic.isEmpty ? "Memo" : hit.entry.topic)")
                            .font(.headline)
                        Text(hit.entry.body).lineLimit(2)
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }
}
```

- [ ] **Step 4: Route content pane based on sidebarSection / selectedTag**

In `RootView.swift`, replace the `FileListView()` slot with:
```swift
Group {
    switch state.sidebarSection {
    case .active, .archived:
        FileListView()
    case .tags:
        if let tag = state.selectedTag {
            TagEntriesView(tag: tag)
        } else {
            TagListView()
        }
    }
}
```

- [ ] **Step 5: Clickable tag chips in preview**

In `PreviewView.swift`, before producing `AttributedString`, rewrite tags:
```swift
private func rewrite(_ s: String) -> String {
    let r = NSRange(s.startIndex..., in: s)
    let re = try! NSRegularExpression(pattern: #"tag:([A-Za-z0-9_-]+)"#)
    let m = NSMutableString(string: s)
    re.replaceMatches(in: m, range: r,
                      withTemplate: "[tag:$1](memoviewer://tag/$1)")
    return m as String
}
```
Use `rewrite(block)` as input to `AttributedString(markdown:)`. Add `.environment(\.openURL, OpenURLAction { url in ... })` at the `PreviewView` root that decodes `memoviewer://tag/<name>` and sets `state.selectedTag` + `state.sidebarSection = .tags`.

- [ ] **Step 6: Build, run, verify**

Switch to Tags; click a tag; see flat entry list; click an entry; the file opens and scrolls to the entry. In rendered preview, click a `tag:foo` chip; sidebar switches to that tag's entry list.

- [ ] **Step 7: Commit**

```bash
git add memoViewer/Services/WorkspaceLoader.swift memoViewer/Views/TagListView.swift \
        memoViewer/Views/TagEntriesView.swift memoViewer/Views/PreviewView.swift \
        memoViewer/Views/RootView.swift memoViewerTests memoViewer.xcodeproj
git commit -m "Add tag filter and clickable tag chips (W7)"
```

---

## Task 15: Polish + acceptance check

- [ ] **Step 1: Run full test suite**

```bash
xcodebuild -project memoViewer.xcodeproj -scheme memoViewer test
```
Expected: all tests pass.

- [ ] **Step 2: Manual acceptance pass (SPEC §5)**

For each workflow W1–W7, walk through it manually and confirm the behavior matches the spec. Capture any deviations in a follow-up issue list.

- [ ] **Step 3: Confirm sandbox + bookmarks survive a relaunch**

Quit the app, relaunch. Confirm registered workspaces reappear and files load without prompting again.

- [ ] **Step 4: Tag v1 release**

```bash
git tag v0.1.0
git log --oneline v0.1.0
```

---

## Deferred (SPEC §8) — not in this plan

- Approve-time timestamp canonicalization
- System-wide "open today" shortcut
- Hierarchical tags
- Stale-bookmark recovery UX
- Tag editing UI
- Multi-window
- Cross-workspace tag indexing
- iCloud / git sync

These are explicitly out of scope for v1. Capture as a follow-up issue list once v1 lands.
