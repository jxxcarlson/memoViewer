import SwiftUI

struct SidebarView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading) {
            Picker("Workspace", selection: $state.selectedWorkspaceID) {
                ForEach(state.workspaces) { ws in
                    Text(ws.name).tag(Optional(ws.id))
                }
            }
            .padding(.horizontal)

            List(selection: $state.sidebarSection) {
                Label("Active",   systemImage: "tray.full").tag(AppState.SidebarSection.active)
                Label("Archive",  systemImage: "tray").tag(AppState.SidebarSection.archived)
                Label("Tags",     systemImage: "tag").tag(AppState.SidebarSection.tags)
            }
        }
    }
}
