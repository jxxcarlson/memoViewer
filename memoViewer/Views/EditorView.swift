import AppKit
import SwiftUI

struct EditorView: View {
    @EnvironmentObject var state: AppState
    @State private var showNewEntry = false

    var body: some View {
        Group {
            if let url = state.selectedFile {
                HStack(spacing: 0) {
                    TextEditor(text: Binding(
                        get: { state.editorBuffer },
                        set: { newValue in
                            state.editorBuffer = newValue
                            state.hasUnsavedChanges = true
                        }
                    ))
                    .font(.system(.body, design: .monospaced))
                    .disabled(isArchived(url))

                    if state.showPreview {
                        Divider()
                        PreviewView(raw: state.editorBuffer)
                    }
                }
                .toolbar { toolbar(for: url) }
                .navigationTitle(titleFor(url))
            } else {
                Text("Select a file").foregroundStyle(.secondary)
            }
        }
        .sheet(isPresented: $showNewEntry) { NewEntrySheet() }
    }

    private func promptNewEntry() {
        if state.hasUnsavedChanges {
            let alert = NSAlert()
            alert.messageText = "You have unsaved changes."
            alert.informativeText = "Save them before adding a new entry, or discard?"
            alert.addButton(withTitle: "Save")
            alert.addButton(withTitle: "Discard")
            alert.addButton(withTitle: "Cancel")
            switch alert.runModal() {
            case .alertFirstButtonReturn:  state.saveFile()
            case .alertSecondButtonReturn: state.hasUnsavedChanges = false
            default: return
            }
        }
        showNewEntry = true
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
            Button("New entry") { promptNewEntry() }
        }
        ToolbarItem {
            Button("Save") { state.saveFile() }
                .keyboardShortcut("s", modifiers: .command)
                .disabled(!state.hasUnsavedChanges || isArchived(url))
        }
        ToolbarItem {
            Button("Approve") {
                let alert = NSAlert()
                alert.messageText = "Approve \(state.selectedFile?.lastPathComponent ?? "")? " +
                    "It will be moved to the archive and become read-only."
                alert.addButton(withTitle: "Approve")
                alert.addButton(withTitle: "Cancel")
                if alert.runModal() == .alertFirstButtonReturn {
                    state.approveCurrentFile()
                }
            }
            .disabled(state.selectedFile.map { $0.deletingLastPathComponent().lastPathComponent != "memos" } ?? true)
        }
        ToolbarItem {
            AppearanceMenu()
        }
        ToolbarItem {
            Toggle(isOn: $state.showPreview) {
                Image(systemName: "sidebar.right")
            }
        }
    }
}
