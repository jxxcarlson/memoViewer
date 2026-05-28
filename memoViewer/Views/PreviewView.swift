import SwiftUI

struct PreviewView: View {
    let raw: String

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(blocks(raw), id: \.self) { block in
                    if let attr = try? AttributedString(
                        markdown: block,
                        options: .init(interpretedSyntax: .full)) {
                        Text(attr).textSelection(.enabled)
                    } else {
                        Text(block)
                    }
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Split on blank lines for paragraph-level rendering.
    private func blocks(_ s: String) -> [String] {
        s.components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}
