# Appearance toggle — design

## Goal

Let the user pick between **System**, **Light**, and **Dark** appearance for memoViewer's window, with a control in the editor toolbar. The choice persists across launches.

Default is **System** — the app follows macOS System Settings unless the user explicitly overrides it.

## User-facing

- A `Menu` toolbar item appears in `EditorView`'s toolbar, between the **Approve** button and the preview **Toggle**. Its label is an SF Symbol:
  - **System** → `circle.lefthalf.filled`
  - **Light**  → `sun.max`
  - **Dark**   → `moon`
- Opening the menu shows three buttons: **System**, **Light**, **Dark**. The currently-selected one carries a checkmark.
- Picking an option immediately switches the window's color scheme. The choice is remembered across app launches.

## Architecture

### New types

- **`Appearance`** enum (in `memoViewer/Models/Appearance.swift`):
  ```swift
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
  Returning `nil` from `colorScheme` lets `.preferredColorScheme(nil)` defer to the system appearance.

### AppState changes

- Add `@Published var appearance: Appearance` with a `didSet` that writes to `UserDefaults.standard` under the key `"appearance"`.
- In `init(store:)`, read the same key back from `UserDefaults` and decode to `Appearance`; default `.system` if absent or malformed.
- `UserDefaults` is deliberately separate from `state.json` — `state.json` is workspace data (the kind of thing that should sync alongside memos in future), `UserDefaults` is UI preference (per-Mac, per-user). They have different lifecycles.

### Views

- **`AppearanceMenu`** (new, `memoViewer/Views/AppearanceMenu.swift`):
  - Reads `@EnvironmentObject var state: AppState`.
  - `Menu { … } label: { Image(systemName: state.appearance.iconName) }`.
  - The menu body is three `Button`s — one per `Appearance.allCases` value — each with a `Label` containing `appearance.displayName` and a leading checkmark `Image` shown only when that case equals the current `state.appearance`.

- **`EditorView`**: add a fourth `ToolbarItem { AppearanceMenu() }` to `toolbar(for:)`, ordered between Approve and the preview Toggle.

- **`RootView`**: apply `.preferredColorScheme(state.appearance.colorScheme)` to the `NavigationSplitView` and the `EmptyStateView` branch so the choice is honoured even before any workspace is registered.

## Persistence

`UserDefaults.standard` under the key `"appearance"`, storing the enum's raw `String` value (`"system"`, `"light"`, `"dark"`). Missing/unknown values fall back to `.system`.

## Testing

One new test file `memoViewerTests/AppearanceTests.swift`:

- `test_appearance_persists_through_userDefaults` — write each case via one `AppState` instance, instantiate a second `AppState`, assert it reads back the same value. Uses an isolated `UserDefaults(suiteName:)` to avoid touching the real defaults database.
- `test_colorScheme_mapping` — `Appearance.system.colorScheme == nil`, `.light → .light`, `.dark → .dark`.

To enable suite-isolated tests, `AppState`'s reads/writes go through an injectable `UserDefaults` parameter (defaulting to `.standard`). Existing call sites stay unchanged; the test passes a fresh `UserDefaults(suiteName: UUID().uuidString)`.

## Non-goals

- Per-window appearance (memoViewer is single-window in v1).
- Keyboard shortcuts for switching appearance.
- A full settings/preferences window — the toolbar Menu is the only entry point.
- Themed accent colors, custom palettes, or anything beyond the system Light/Dark schemes.
- Syncing the choice across devices (UserDefaults is per-Mac).
