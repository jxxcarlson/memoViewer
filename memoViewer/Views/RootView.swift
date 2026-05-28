import SwiftUI

struct RootView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        if state.workspaces.isEmpty {
            EmptyStateView()
        } else {
            NavigationSplitView {
                SidebarView()
            } content: {
                FileListView()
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
}
