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
            state.addWorkspace(ws, resolvedURL: url)
        } catch {
            NSApp.presentError(error)
        }
    }
}
