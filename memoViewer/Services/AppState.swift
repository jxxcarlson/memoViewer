import Combine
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
    @Published var showPreview: Bool = true
    @Published var appearance: Appearance = .system {
        didSet { defaults.set(appearance.rawValue, forKey: Self.appearanceKey) }
    }

    enum SidebarSection: Hashable { case active, archived, tags }

    private let store: StateStore
    private let watcher = FileWatcher()
    private let defaults: UserDefaults
    private static let appearanceKey = "appearance"

    // workspace.id (rootPath) -> resolved, security-scoped URL.
    // Held for the lifetime of the app; we deliberately do NOT call
    // stopAccessingSecurityScopedResource on these.
    private var resolvedRoots: [String: URL] = [:]

    init(store: StateStore = StateStore(),
         defaults: UserDefaults = .standard) {
        self.store = store
        self.defaults = defaults

        // Restore persisted appearance choice; fall back to .system on missing
        // or malformed values. Read before assignment so didSet doesn't fire
        // and overwrite the just-loaded value with the default.
        if let raw = defaults.string(forKey: Self.appearanceKey),
           let restored = Appearance(rawValue: raw),
           restored != self.appearance {
            self.appearance = restored
        }

        if let loaded = try? store.load() {
            self.workspaces = loaded
            self.selectedWorkspaceID = loaded.first?.id
            resolveAllBookmarks()
        }
    }

    // Workaround for a Swift runtime crash in macOS 15.7 where the implicit
    // @MainActor-isolated deinit double-frees a TaskLocal lookup scope when
    // AppState is deallocated under XCTest. Explicit nonisolated deinit
    // sidesteps the buggy executor-hop machinery.
    nonisolated deinit {}

    var selectedWorkspace: Workspace? {
        workspaces.first { $0.id == selectedWorkspaceID }
    }

    func workspaceURL(for ws: Workspace) -> URL? {
        resolvedRoots[ws.id]
    }

    var selectedWorkspaceURL: URL? {
        selectedWorkspace.flatMap(workspaceURL(for:))
    }

    func addWorkspace(_ ws: Workspace, resolvedURL: URL) {
        // The URL from NSOpenPanel is already security-scoped; start access
        // explicitly so behaviour matches the relaunch path.
        _ = resolvedURL.startAccessingSecurityScopedResource()
        resolvedRoots[ws.id] = resolvedURL
        workspaces.append(ws)
        selectedWorkspaceID = ws.id
        try? store.save(workspaces)
        startWatchingCurrentWorkspace()
    }

    /// Resolves every persisted workspace's bookmark into a security-scoped URL,
    /// starts access, and stashes the URL in `resolvedRoots`. Regenerates stale
    /// bookmarks and re-saves the workspace list if any were refreshed.
    /// Failures (missing folder, malformed bookmark) are logged and the
    /// workspace is left without a resolved URL — the UI will treat it as
    /// unreachable but won't crash.
    private func resolveAllBookmarks() {
        var refreshed = false
        var updated = workspaces
        for (idx, ws) in workspaces.enumerated() {
            var stale = false
            do {
                let url = try URL(
                    resolvingBookmarkData: ws.bookmark,
                    options: .withSecurityScope,
                    relativeTo: nil,
                    bookmarkDataIsStale: &stale)
                _ = url.startAccessingSecurityScopedResource()
                resolvedRoots[ws.id] = url
                if stale {
                    do {
                        let fresh = try url.bookmarkData(
                            options: .withSecurityScope,
                            includingResourceValuesForKeys: nil,
                            relativeTo: nil)
                        updated[idx] = Workspace(
                            name: ws.name,
                            rootPath: ws.rootPath,
                            bookmark: fresh)
                        refreshed = true
                    } catch {
                        print("memoViewer: failed to refresh stale bookmark for \(ws.rootPath): \(error)")
                    }
                }
            } catch {
                print("memoViewer: failed to resolve bookmark for \(ws.rootPath): \(error)")
            }
        }
        if refreshed {
            workspaces = updated
            try? store.save(workspaces)
        }
    }

    func loadFile(_ url: URL) {
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            editorBuffer = text
            selectedFile = url
            hasUnsavedChanges = false
            startWatchingCurrentWorkspace()
        } catch {
            NSApp.presentError(error)
        }
    }

    func startWatchingCurrentWorkspace() {
        guard let root = selectedWorkspaceURL else { return }
        watcher.stopAll()
        watcher.watchDirectories([
            root.appendingPathComponent("memos").path,
            root.appendingPathComponent("memos-archive").path
        ]) { [weak self] in
            Task { @MainActor in
                self?.objectWillChange.send()    // FileListView re-reads on next render
            }
        }
        if let url = selectedFile {
            watcher.watchFile(url) { [weak self] in
                Task { @MainActor in
                    self?.handleExternalChange()
                }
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

    func saveFile() {
        guard let url = selectedFile else { return }
        do {
            try editorBuffer.write(to: url, atomically: true, encoding: .utf8)
            hasUnsavedChanges = false
        } catch {
            NSApp.presentError(error)
        }
    }

    func approveCurrentFile() {
        guard let url = selectedFile,
              let root = selectedWorkspaceURL,
              url.deletingLastPathComponent().lastPathComponent == "memos"
        else { return }

        // Save pending edits first.
        if hasUnsavedChanges { saveFile() }

        let dest = root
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

    func appendNewEntry(topic: String) {
        guard let root = selectedWorkspaceURL else { return }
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
}
