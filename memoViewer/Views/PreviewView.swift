import SwiftUI

struct PreviewView: View {
    @EnvironmentObject var state: AppState
    let raw: String

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(blocks(raw), id: \.self) { block in
                    if let attr = try? AttributedString(
                        markdown: rewrite(block),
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
        .environment(\.openURL, OpenURLAction { url in
            guard url.scheme == "memoviewer", url.host == "tag" else {
                return .systemAction
            }
            let name = url.pathComponents.dropFirst().first ?? ""
            if !name.isEmpty {
                state.selectedTag = Tag(name)
                state.sidebarSection = .tags
            }
            return .handled
        })
    }

    /// Split on blank lines for paragraph-level rendering.
    private func blocks(_ s: String) -> [String] {
        s.components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    /// Rewrite `tag:foo` occurrences as markdown links so they render as
    /// clickable chips routed via `memoviewer://tag/<name>`.
    private func rewrite(_ s: String) -> String {
        let r = NSRange(s.startIndex..., in: s)
        let re = try! NSRegularExpression(pattern: #"tag:([A-Za-z0-9_-]+)"#)
        let m = NSMutableString(string: s)
        re.replaceMatches(in: m, range: r,
                          withTemplate: "[tag:$1](memoviewer://tag/$1)")
        return m as String
    }
}
