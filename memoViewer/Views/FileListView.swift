import SwiftUI

struct FileListView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        if let root = state.selectedWorkspaceURL {
            let listing = WorkspaceLoader.enumerate(workspaceRoot: root)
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
