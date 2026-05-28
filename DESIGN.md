Here's a practical path from "Xcode project sitting on disk" to "Claude Code writing the app with you."

1. Install Claude Code

```bash
# macOS, one line:
curl -fsSL https://claude.ai/install.sh | bash
```

Or via npm if you prefer: `npm install -g @anthropic-ai/claude-code`.

Then log in:

```bash
claude /login
```

Sign in with your Claude.ai account (Pro/Max usage applies) — or set `ANTHROPIC_API_KEY` if you want to bill against API credits instead.

2. Open Claude Code in the project

```bash
cd ~/path/to/memoViewer   # the folder that contains memoViewer.xcodeproj
claude
```

That's it — you're now in an interactive session rooted at the project. Claude can read/edit any file under that directory.

3. Seed a `CLAUDE.md`

This file is automatically loaded into every session. Put project-specific facts here so you don't repeat them. A starter for your app:

```markdown
# memoViewer

A lightweight macOS (SwiftUI) app for viewing and editing markdown "memo" files
in user-designated folders.

## Stack
- Swift 5.x, SwiftUI, macOS 14+
- No third-party deps yet — prefer Apple frameworks first

## Conventions
- One view per file, named `XxxView.swift`
- Models in `Models/`, views in `Views/`, services in `Services/`
- File-watching via `DispatchSource` or `FSEvents`
- Markdown rendering: SwiftUI's built-in `Text(AttributedString(markdown:))`
  to start; revisit if we need richer rendering

## How to build / test
- Build:  `xcodebuild -project memoViewer.xcodeproj -scheme memoViewer build`
- Test:   `xcodebuild -project memoViewer.xcodeproj -scheme memoViewer test`
- Run:    open `memoViewer.xcodeproj` in Xcode and ⌘R, or `open` the built .app
```

Adjust to whatever you actually picked (AppKit vs SwiftUI, target OS, etc.). You can also run `/init` inside Claude Code and it'll generate a first draft of this file by exploring the repo.

4. The workflow that actually works

Don't ask for the whole app in one prompt. Claude Code is best driven feature-by-feature with verification in between. A good first session looks like:

1. "Read the project, summarize the current state, and tell me what's in the Xcode target."
2. "Add a sidebar that lets the user pick a folder and lists all `.md` files inside it. Use a SwiftUI `NavigationSplitView`."
3. Build (⌘B in Xcode, or `xcodebuild …` — Claude can run this itself).
4. "Now add a detail pane that renders the selected file's markdown as read-only."
5. "Now make the detail pane editable, saving on blur with a debounced write."
6. "Add file-watching so external edits show up live."

Between steps: build, run, eyeball, then go again. Letting Claude run `xcodebuild` itself is fine — it'll catch its own compile errors and fix them.

5. Xcode-specific tips

- Adding new files to the target. This is the one rough edge — `.xcodeproj` is a pbxproj file Claude can edit, but it's fragile. Easier flow: let Claude create the `.swift` file on disk, then drag it into the Xcode navigator yourself (or use `xcodeproj` Ruby gem / `xcodegen` if you want it automated). For greenfield projects, many people switch to a Swift Package + an Xcode shell target to dodge this entirely.
- Schemes & signing. Have Claude leave these alone unless you ask.
- Simulator vs Mac app. If it's a Mac app, `open path/to/memoViewer.app` after build to launch. For iOS, `xcrun simctl` works but is fiddly — usually easier to ⌘R from Xcode.

6. Before you write code — consider brainstorming first

Since this is greenfield, a 5-minute design pass pays for itself. Inside Claude Code, try:

> Let's brainstorm memoViewer before any code. Ask me about: which folders count as "designated," how memos are organized inside them, whether edits sync back to disk live or on save, what the sidebar should look like, and what "lightweight" means to me concretely.

Claude has a `brainstorming` skill that'll walk you through eliciting the design before writing a line of Swift. Way better than discovering on prompt #12 that you wanted a tag system you never mentioned.

If you want, paste your current project structure (`ls -R` from the project root, or just the `Sources/` tree) and I can sketch the exact first prompts to feed Claude Code to get the skeleton in place.
