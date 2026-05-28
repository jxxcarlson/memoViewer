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
