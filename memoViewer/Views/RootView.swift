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
                Text("Editor")
            }
        }
    }
}
