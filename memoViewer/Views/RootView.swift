import SwiftUI

struct RootView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Group {
            if state.workspaces.isEmpty {
                EmptyStateView()
            } else {
                NavigationSplitView {
                    SidebarView()
                } content: {
                    Group {
                        switch state.sidebarSection {
                        case .active, .archived:
                            FileListView()
                        case .tags:
                            if let tag = state.selectedTag {
                                TagEntriesView(tag: tag)
                            } else {
                                TagListView()
                            }
                        }
                    }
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
        .preferredColorScheme(state.appearance.colorScheme)
    }
}
