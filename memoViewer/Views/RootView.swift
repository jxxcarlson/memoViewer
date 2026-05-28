import SwiftUI

struct RootView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        if state.workspaces.isEmpty {
            EmptyStateView()
        } else {
            NavigationSplitView {
                Text("Sidebar")
            } content: {
                Text("File list")
            } detail: {
                Text("Editor")
            }
        }
    }
}
