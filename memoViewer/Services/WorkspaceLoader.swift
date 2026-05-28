import Foundation

enum WorkspaceLoader {
    struct Listing {
        let active: [URL]      // sorted newest-first
        let archived: [URL]
    }

    struct TaggedEntry: Identifiable {
        let id = UUID()
        let file: URL
        let date: String
        let entry: Entry
    }

    private static let dateRE = try! NSRegularExpression(
        pattern: #"^\d{4}-\d{2}-\d{2}\.md$"#
    )

    static func enumerate(workspaceRoot: URL) -> Listing {
        Listing(active: list(workspaceRoot.appendingPathComponent("memos")),
                archived: list(workspaceRoot.appendingPathComponent("memos-archive")))
    }

    static func tagIndex(workspaceRoot: URL) -> (counts: [Tag: Int],
                                                  entries: [Tag: [TaggedEntry]]) {
        let listing = enumerate(workspaceRoot: workspaceRoot)
        var counts: [Tag: Int] = [:]
        var entries: [Tag: [TaggedEntry]] = [:]
        for url in listing.active + listing.archived {
            guard let raw = try? String(contentsOf: url, encoding: .utf8) else { continue }
            let date = url.deletingPathExtension().lastPathComponent
            for e in MemoParser.parse(raw) {
                for t in e.tags {
                    counts[t, default: 0] += 1
                    entries[t, default: []].append(TaggedEntry(file: url, date: date, entry: e))
                }
            }
        }
        return (counts, entries)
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
