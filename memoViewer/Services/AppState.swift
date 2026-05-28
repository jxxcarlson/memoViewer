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
}
