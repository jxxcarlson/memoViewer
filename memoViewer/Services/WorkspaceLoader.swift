import Foundation

enum WorkspaceLoader {
    struct Listing {
        let active: [URL]      // sorted newest-first
        let archived: [URL]
    }

    private static let dateRE = try! NSRegularExpression(
        pattern: #"^\d{4}-\d{2}-\d{2}\.md$"#
    )

    static func enumerate(workspaceRoot: URL) -> Listing {
        Listing(active: list(workspaceRoot.appendingPathComponent("memos")),
                archived: list(workspaceRoot.appendingPathComponent("memos-archive")))
    }

    private static func list(_ dir: URL) -> [URL] {
        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles, .skipsSubdirectoryDescendants])
        else { return [] }

        return contents
            .filter { url in
                (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == false
            }
            .filter { url in
                let name = url.lastPathComponent
                let r = NSRange(name.startIndex..., in: name)
                return dateRE.firstMatch(in: name, range: r) != nil
            }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }
}
