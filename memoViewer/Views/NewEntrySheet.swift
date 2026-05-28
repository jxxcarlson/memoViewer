import SwiftUI

struct NewEntrySheet: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var state: AppState
    @State private var topic: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New entry").font(.title2)
            TextField("Topic (leave blank for \"Memo\")", text: $topic)
                .textFieldStyle(.roundedBorder)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Add entry") {
                    state.appendNewEntry(topic: topic)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 400)
    }
}
