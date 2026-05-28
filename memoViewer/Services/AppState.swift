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

    enum SidebarSection: Hashable { case active, archived, tags }

    private let store: StateStore
    private let watcher = FileWatcher()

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
        startWatchingCurrentWorkspace()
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
        guard let ws = selectedWorkspace else { return }
        let root = URL(fileURLWithPath: ws.rootPath)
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
}
