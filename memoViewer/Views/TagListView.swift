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
