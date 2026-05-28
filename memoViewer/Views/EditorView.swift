import SwiftUI

struct EditorView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Group {
            if let url = state.selectedFile {
                TextEditor(text: Binding(
                    get: { state.editorBuffer },
                    set: { newValue in
                        state.editorBuffer = newValue
                        state.hasUnsavedChanges = true
                    }
                ))
                .font(.system(.body, design: .monospaced))
                .disabled(isArchived(url))
                .toolbar { toolbar(for: url) }
                .navigationTitle(titleFor(url))
            } else {
                Text("Select a file").foregroundStyle(.secondary)
            }
        }
    }

    private func isArchived(_ url: URL) -> Bool {
        url.deletingLastPathComponent().lastPathComponent == "memos-archive"
    }

    private func titleFor(_ url: URL) -> String {
        let base = url.deletingPathExtension().lastPathComponent
        return state.hasUnsavedChanges ? "• \(base)" : base
    }

    @ToolbarContentBuilder
    private func toolbar(for url: URL) -> some ToolbarContent {
        ToolbarItem {
            Button("Save") { state.saveFile() }
                .keyboardShortcut("s", modifiers: .command)
                .disabled(!state.hasUnsavedChanges || isArchived(url))
        }
    }
}
