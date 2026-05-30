# Appearance Toggle Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a System / Light / Dark appearance choice to memoViewer, controlled from a toolbar menu and persisted via UserDefaults.

**Architecture:** A pure-data `Appearance` enum maps each case to a SwiftUI `ColorScheme?`, an SF Symbol icon name, and a display name. `AppState` holds the current choice as a `@Published` property backed by an injectable `UserDefaults` (so tests can use an isolated suite). `RootView` applies `.preferredColorScheme(state.appearance.colorScheme)` once at the root so both the empty-state branch and the `NavigationSplitView` branch react. A new `AppearanceMenu` view goes into `EditorView`'s toolbar between **Approve** and the preview **Toggle**.

**Tech Stack:** Swift 5.x, SwiftUI, macOS 14+, XCTest, Foundation `UserDefaults`. Apple frameworks only.

Source of truth for design: [docs/superpowers/specs/2026-05-30-appearance-toggle-design.md](../specs/2026-05-30-appearance-toggle-design.md).

---

## File structure

```
memoViewer/
├── Models/
│   └── Appearance.swift               ← NEW: enum + colorScheme/iconName/displayName
├── Services/
│   └── AppState.swift                 ← MODIFY: add appearance + UserDefaults wiring
└── Views/
    ├── AppearanceMenu.swift           ← NEW: toolbar Menu with three Buttons
    ├── EditorView.swift               ← MODIFY: add AppearanceMenu ToolbarItem
    └── RootView.swift                 ← MODIFY: apply .preferredColorScheme
memoViewerTests/
└── AppearanceTests.swift              ← NEW: enum mapping + persistence round-trip
```

The project uses `PBXFileSystemSynchronizedRootGroup`. New `.swift` files dropped under `memoViewer/` or `memoViewerTests/` auto-include in their respective targets. **Do not edit `project.pbxproj`.**

The project sets `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`. `AppState` is already `@MainActor`; `Appearance` is a value type and doesn't need annotation.

---

## Task 1: Appearance enum

**Files:**
- Create: `memoViewer/Models/Appearance.swift`
- Test:   `memoViewerTests/AppearanceTests.swift`

- [ ] **Step 1: Write the failing tests**

`memoViewerTests/AppearanceTests.swift`:

```swift
import XCTest
import SwiftUI
@testable import memoViewer

final class AppearanceTests: XCTestCase {
    func test_colorScheme_systemIsNil() {
        XCTAssertNil(Appearance.system.colorScheme)
    }

    func test_colorScheme_lightIsLight() {
        XCTAssertEqual(Appearance.light.colorScheme, .light)
    }

    func test_colorScheme_darkIsDark() {
        XCTAssertEqual(Appearance.dark.colorScheme, .dark)
    }

    func test_displayName_humanReadable() {
        XCTAssertEqual(Appearance.system.displayName, "System")
        XCTAssertEqual(Appearance.light.displayName,  "Light")
        XCTAssertEqual(Appearance.dark.displayName,   "Dark")
    }

    func test_iconName_isAnSFSymbol() {
        XCTAssertEqual(Appearance.system.iconName, "circle.lefthalf.filled")
        XCTAssertEqual(Appearance.light.iconName,  "sun.max")
        XCTAssertEqual(Appearance.dark.iconName,   "moon")
    }

    func test_rawValue_stable() {
        XCTAssertEqual(Appearance.system.rawValue, "system")
        XCTAssertEqual(Appearance.light.rawValue,  "light")
        XCTAssertEqual(Appearance.dark.rawValue,   "dark")
    }

    func test_allCases_ordered() {
        XCTAssertEqual(Appearance.allCases, [.system, .light, .dark])
    }
}
```

- [ ] **Step 2: Run tests, expect FAIL**

```bash
xcodebuild -project memoViewer.xcodeproj -scheme memoViewer test \
    -only-testing:memoViewerTests/AppearanceTests 2>&1 | tail -30
```
Expected: FAIL — "Cannot find 'Appearance' in scope" on every assertion.

- [ ] **Step 3: Implement Appearance**

`memoViewer/Models/Appearance.swift`:

```swift
import SwiftUI

/// User-selectable window appearance. `.system` defers to macOS System Settings.
enum Appearance: String, CaseIterable, Codable {
    case system, light, dark

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light:  return .light
        case .dark:   return .dark
        }
    }

    var iconName: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light:  return "sun.max"
        case .dark:   return "moon"
        }
    }

    var displayName: String {
        switch self {
        case .system: return "System"
        case .light:  return "Light"
        case .dark:   return "Dark"
        }
    }
}
```

`CaseIterable` is required so `AppearanceMenu` (Task 3) can iterate `Appearance.allCases`. `Codable` is included for parity with the rest of the model layer; the persistence path in this plan goes through `rawValue` rather than `JSONEncoder`, but having `Codable` is cheap and may be useful later.

- [ ] **Step 4: Run tests, expect PASS** (7/7)

```bash
xcodebuild -project memoViewer.xcodeproj -scheme memoViewer test \
    -only-testing:memoViewerTests/AppearanceTests 2>&1 | tail -20
```

Expected: 7/7 pass.

- [ ] **Step 5: Confirm full suite still green**

```bash
xcodebuild -project memoViewer.xcodeproj -scheme memoViewer test 2>&1 | tail -20
```
Expected: 24 tests pass (17 existing + 7 new).

- [ ] **Step 6: Commit**

```bash
git add memoViewer/Models/Appearance.swift memoViewerTests/AppearanceTests.swift
git commit -m "$(cat <<'EOF'
Add Appearance enum (system/light/dark) with ColorScheme mapping

The .system case maps to nil so .preferredColorScheme(nil) defers to
macOS System Settings; .light and .dark force the corresponding
SwiftUI ColorScheme. Each case also carries an SF Symbol icon name and
a human display name for the toolbar Menu.

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>
EOF
)"
```

---

## Task 2: Persist appearance via UserDefaults in AppState

**Files:**
- Modify: `memoViewer/Services/AppState.swift`
- Modify: `memoViewerTests/AppearanceTests.swift` (add persistence test)

This task adds a `@Published var appearance: Appearance` to `AppState`, reads its initial value from `UserDefaults` on init, and writes back on every change via `didSet`. To keep the test isolated from the real defaults database, the `UserDefaults` instance is injected through `AppState.init` with a default of `.standard`.

- [ ] **Step 1: Write the failing persistence test**

Append to `memoViewerTests/AppearanceTests.swift` (inside the existing `final class AppearanceTests`):

```swift
@MainActor
func test_appState_appearance_persists() throws {
    let suiteName = "test-appearance-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { UserDefaults().removePersistentDomain(forName: suiteName) }

    // Use a temp StateStore so we don't touch the real ~/Library state.
    let storeURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("appearance-state-\(UUID().uuidString).json")
    let store = StateStore(fileURL: storeURL)

    let a = AppState(store: store, defaults: defaults)
    XCTAssertEqual(a.appearance, .system, "default should be .system")

    a.appearance = .dark

    let b = AppState(store: store, defaults: defaults)
    XCTAssertEqual(b.appearance, .dark, "second instance should read back what first wrote")
}

@MainActor
func test_appState_appearance_malformedValue_fallsBackToSystem() {
    let suiteName = "test-appearance-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { UserDefaults().removePersistentDomain(forName: suiteName) }
    defaults.set("bogus", forKey: "appearance")

    let storeURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("appearance-state-\(UUID().uuidString).json")
    let a = AppState(store: StateStore(fileURL: storeURL), defaults: defaults)
    XCTAssertEqual(a.appearance, .system)
}
```

`@MainActor` is required on each test method because `AppState` is `@MainActor`-isolated. `StateStore(fileURL:)` already exists from Task 4 of the v1 plan and accepts an explicit URL — point it at a temp file so the tests never touch real state.

- [ ] **Step 2: Run tests, expect FAIL**

```bash
xcodebuild -project memoViewer.xcodeproj -scheme memoViewer test \
    -only-testing:memoViewerTests/AppearanceTests 2>&1 | tail -30
```
Expected: FAIL — `AppState.init(store:defaults:)` does not exist; `appearance` is not a member of `AppState`.

- [ ] **Step 3: Add the appearance property and init parameter to AppState**

Modify `memoViewer/Services/AppState.swift`:

a) At the top of the class, alongside the other `@Published` properties (after `@Published var showPreview: Bool = true`), add:

```swift
    @Published var appearance: Appearance = .system {
        didSet { defaults.set(appearance.rawValue, forKey: Self.appearanceKey) }
    }
```

b) Below the existing `private let watcher = FileWatcher()` line, add:

```swift
    private let defaults: UserDefaults
    private static let appearanceKey = "appearance"
```

c) Change the existing `init(store:)` to also accept a `UserDefaults`. Replace:

```swift
    init(store: StateStore = StateStore()) {
        self.store = store
        if let loaded = try? store.load() {
            self.workspaces = loaded
            self.selectedWorkspaceID = loaded.first?.id
            resolveAllBookmarks()
        }
    }
```

with:

```swift
    init(store: StateStore = StateStore(),
         defaults: UserDefaults = .standard) {
        self.store = store
        self.defaults = defaults

        // Restore persisted appearance choice; fall back to .system on missing
        // or malformed values. Read before assignment so didSet doesn't fire
        // and overwrite the just-loaded value with the default.
        if let raw = defaults.string(forKey: Self.appearanceKey),
           let restored = Appearance(rawValue: raw) {
            self.appearance = restored
        }

        if let loaded = try? store.load() {
            self.workspaces = loaded
            self.selectedWorkspaceID = loaded.first?.id
            resolveAllBookmarks()
        }
    }
```

The `if let raw = defaults.string(...)` block runs *before* any writes, but Swift fires `didSet` on assignment even inside `init` once all stored properties are initialized — except for the very first assignment. Since `appearance` has a default value `.system` at declaration, the assignment inside `init` IS a "second" assignment from the compiler's perspective and *will* fire `didSet`. That's fine: writing `dark`'s rawValue back to defaults is idempotent (we just read it from there). If you need to avoid the write entirely, gate it on equality:

```swift
        if let raw = defaults.string(forKey: Self.appearanceKey),
           let restored = Appearance(rawValue: raw),
           restored != self.appearance {
            self.appearance = restored
        }
```

Use the gated form to keep the test runs free of incidental writes.

- [ ] **Step 4: Run tests, expect PASS** (9/9 in AppearanceTests)

```bash
xcodebuild -project memoViewer.xcodeproj -scheme memoViewer test \
    -only-testing:memoViewerTests/AppearanceTests 2>&1 | tail -20
```

Expected: 9/9 pass (7 from Task 1 + 2 new persistence tests).

- [ ] **Step 5: Confirm full suite still green**

```bash
xcodebuild -project memoViewer.xcodeproj -scheme memoViewer test 2>&1 | tail -20
```

Expected: 26 tests pass (17 existing + 9 AppearanceTests).

- [ ] **Step 6: Commit**

```bash
git add memoViewer/Services/AppState.swift memoViewerTests/AppearanceTests.swift
git commit -m "$(cat <<'EOF'
Persist Appearance choice in AppState via injectable UserDefaults

AppState now holds @Published var appearance: Appearance, restored from
UserDefaults under the key "appearance" on init and written back on
every change. The UserDefaults instance is injectable so tests can use
an isolated suite without touching the real defaults database.

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>
EOF
)"
```

---

## Task 3: AppearanceMenu view

**Files:**
- Create: `memoViewer/Views/AppearanceMenu.swift`

This is a pure SwiftUI view; its behavior is exercised by the manual acceptance pass and the AppState tests above. No new XCTest cases — SwiftUI menu rendering isn't worth unit-testing directly here.

- [ ] **Step 1: Create AppearanceMenu**

`memoViewer/Views/AppearanceMenu.swift`:

```swift
import SwiftUI

struct AppearanceMenu: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Menu {
            ForEach(Appearance.allCases, id: \.self) { option in
                Button {
                    state.appearance = option
                } label: {
                    if option == state.appearance {
                        Label(option.displayName, systemImage: "checkmark")
                    } else {
                        Text(option.displayName)
                    }
                }
            }
        } label: {
            Image(systemName: state.appearance.iconName)
        }
        .help("Appearance")
    }
}
```

Notes:

- `Menu`'s items are `Button`s; SwiftUI styles them as menu rows automatically. The leading `checkmark` SF Symbol is the conventional macOS menu-checkmark.
- The `.help("Appearance")` tooltip is small polish — the icon alone is ambiguous out of context.
- `Appearance: String, CaseIterable` makes `\.self` a valid `ForEach` `id`.

- [ ] **Step 2: Build to confirm it compiles**

```bash
xcodebuild -project memoViewer.xcodeproj -scheme memoViewer build 2>&1 | tail -15
```

Expected: BUILD SUCCEEDED. The view isn't wired anywhere yet (Task 4) so it compiles but doesn't render.

- [ ] **Step 3: Commit**

```bash
git add memoViewer/Views/AppearanceMenu.swift
git commit -m "$(cat <<'EOF'
Add AppearanceMenu toolbar view

Menu with three Buttons (one per Appearance.allCases value); the
currently-selected option carries a leading checkmark. The menu label
is the SF Symbol for the current selection.

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>
EOF
)"
```

---

## Task 4: Wire AppearanceMenu into EditorView toolbar and apply .preferredColorScheme in RootView

**Files:**
- Modify: `memoViewer/Views/EditorView.swift`
- Modify: `memoViewer/Views/RootView.swift`

- [ ] **Step 1: Add AppearanceMenu to EditorView's toolbar**

In `memoViewer/Views/EditorView.swift`, inside `@ToolbarContentBuilder private func toolbar(for url: URL) -> some ToolbarContent`, insert a new `ToolbarItem` between the existing **Approve** button and the **Toggle** preview item. The current order is: New entry, Save, Approve, Toggle. The new order should be: New entry, Save, Approve, **AppearanceMenu**, Toggle.

Find this block:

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
        ToolbarItem {
            Toggle(isOn: $state.showPreview) {
                Image(systemName: "sidebar.right")
            }
        }
```

Insert one new `ToolbarItem` between them:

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
        ToolbarItem {
            AppearanceMenu()
        }
        ToolbarItem {
            Toggle(isOn: $state.showPreview) {
                Image(systemName: "sidebar.right")
            }
        }
```

- [ ] **Step 2: Apply .preferredColorScheme in RootView**

The current `memoViewer/Views/RootView.swift` body is:

```swift
    var body: some View {
        if state.workspaces.isEmpty {
            EmptyStateView()
        } else {
            NavigationSplitView {
                SidebarView()
            } content: {
                ...
            } detail: {
                ...
            }
            .onChange(of: state.selectedWorkspaceID) { _, _ in
                state.startWatchingCurrentWorkspace()
            }
            .onAppear { state.startWatchingCurrentWorkspace() }
        }
    }
```

Replace the entire body's `if/else` with a Group so we can apply `.preferredColorScheme` once at the bottom and have it cover both branches. Final form:

```swift
    var body: some View {
        Group {
            if state.workspaces.isEmpty {
                EmptyStateView()
            } else {
                NavigationSplitView {
                    SidebarView()
                } content: {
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
                } detail: {
                    EditorView()
                        .onChange(of: state.selectedFile) { _, newValue in
                            if let url = newValue { state.loadFile(url) }
                        }
                }
                .onChange(of: state.selectedWorkspaceID) { _, _ in
                    state.startWatchingCurrentWorkspace()
                }
                .onAppear { state.startWatchingCurrentWorkspace() }
            }
        }
        .preferredColorScheme(state.appearance.colorScheme)
    }
```

The `.preferredColorScheme` modifier accepts an optional `ColorScheme`; `nil` (from `.system`) lets SwiftUI defer to the system. The empty-state and main-content branches now both inherit the choice.

- [ ] **Step 3: Build to confirm it compiles**

```bash
xcodebuild -project memoViewer.xcodeproj -scheme memoViewer build 2>&1 | tail -15
```

Expected: BUILD SUCCEEDED.

- [ ] **Step 4: Run full test suite to confirm no regressions**

```bash
xcodebuild -project memoViewer.xcodeproj -scheme memoViewer test 2>&1 | tail -20
```

Expected: 26 tests pass.

- [ ] **Step 5: Commit**

```bash
git add memoViewer/Views/EditorView.swift memoViewer/Views/RootView.swift
git commit -m "$(cat <<'EOF'
Wire AppearanceMenu into EditorView toolbar and apply preferred color scheme

The toolbar gains an AppearanceMenu item between Approve and the
preview Toggle. RootView wraps its branches in a Group so
.preferredColorScheme(state.appearance.colorScheme) applies to both
the empty-state screen and the NavigationSplitView.

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>
EOF
)"
```

---

## Task 5: Manual acceptance pass

This is a single human-driven verification step. Run the app, exercise the toggle, confirm the choice survives a relaunch.

- [ ] **Step 1: Launch and verify default**

⌘R in Xcode. The first launch (or any launch after `UserDefaults` has no `"appearance"` key) should follow macOS System Settings. The toolbar icon should be `circle.lefthalf.filled`.

- [ ] **Step 2: Switch to Light**

Open the appearance menu → click **Light**. Confirm:
- The window immediately switches to Light mode (white backgrounds).
- The toolbar icon changes to `sun.max`.
- Re-opening the menu shows a checkmark next to **Light**.

- [ ] **Step 3: Switch to Dark**

Open the menu → click **Dark**. Confirm:
- The window immediately switches to Dark mode (dark backgrounds).
- The toolbar icon changes to `moon`.
- The menu shows the checkmark next to **Dark**.

- [ ] **Step 4: Switch back to System**

Open the menu → click **System**. Confirm the window matches macOS System Settings and the icon is `circle.lefthalf.filled` again.

- [ ] **Step 5: Verify persistence across relaunch**

While in Dark mode, quit memoViewer (⌘Q). Relaunch. Confirm the window comes up in Dark mode immediately (no flash of Light) and the toolbar icon is `moon`.

- [ ] **Step 6: Verify on the empty-state screen**

Quit, delete `state.json`:

```bash
rm ~/Library/Containers/jxxcarlson.memoViewer/Data/Library/Application\ Support/memoViewer/state.json
```

Relaunch. The empty-state screen ("Add a workspace to get started") should render in the persisted color scheme — the toolbar isn't visible on the empty-state branch (no detail view), so to test you'd need to re-register a workspace and switch from there. (This is just a visual sanity check; nothing functional depends on it.)

- [ ] **Step 7: Done — no commit needed (manual acceptance only)**

If anything in steps 1–6 misbehaves, file an issue or hand off to a fix task. Otherwise the feature is complete.

---

## After all tasks

Run the full suite one more time:

```bash
xcodebuild -project memoViewer.xcodeproj -scheme memoViewer test 2>&1 | tail -10
```

Expected: 26 tests, all pass.

`git log --oneline` should show four new commits on top of `2c49961` (the prior HEAD): one per task 1–4. Task 5 is manual-only and produces no commit.

The feature is small enough that no version bump is warranted; if you want one, tag `v0.2.0` once Task 5 acceptance succeeds.
