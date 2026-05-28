import Foundation

enum MemoParser {
    /// Parse a full memo-file's text into entries.
    /// Entry headers: `## H:MM SEP TOPIC?` where SEP ∈ {",", "—"}.
    static func parse(_ raw: String) -> [Entry] {
        let lines = raw.components(separatedBy: "\n")
        var entries: [Entry] = []
        var current: (time: String, topic: String, body: [String])? = nil

        func flush() {
            guard let c = current else { return }
            let body = c.body.joined(separator: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            entries.append(Entry(time: c.time,
                                 topic: c.topic,
                                 body: body,
                                 tags: extractTags(from: body)))
        }

        for line in lines {
            if let (t, topic) = parseHeader(line) {
                flush()
                current = (t, topic, [])
            } else if current != nil {
                current!.body.append(line)
            }
        }
        flush()
        return entries
    }

    /// Build the canonical entry header for writes: `## HH:MM — Topic`.
    /// Empty topic becomes "Memo".
    static func renderHeader(time: String, topic: String) -> String {
        let t = topic.trimmingCharacters(in: .whitespaces)
        return "## \(time) — \(t.isEmpty ? "Memo" : t)"
    }

    // MARK: - private

    private static let headerRE = try! NSRegularExpression(
        pattern: #"^##\s+(\d{1,2}):(\d{2})\s*(?:([,—])\s*(.*))?$"#
    )

    private static func parseHeader(_ line: String) -> (String, String)? {
        let range = NSRange(line.startIndex..., in: line)
        guard let m = headerRE.firstMatch(in: line, range: range) else { return nil }
        let hh = (line as NSString).substring(with: m.range(at: 1))
        let mm = (line as NSString).substring(with: m.range(at: 2))
        let topic: String = {
            guard m.range(at: 4).location != NSNotFound else { return "" }
            return (line as NSString).substring(with: m.range(at: 4))
                .trimmingCharacters(in: .whitespaces)
        }()
        let padded = String(format: "%02d:%@", Int(hh) ?? 0, mm)
        return (padded, topic)
    }

    private static let tagRE = try! NSRegularExpression(
        pattern: #"tag:([A-Za-z0-9_-]+)"#
    )

    private static func extractTags(from body: String) -> [Tag] {
        let range = NSRange(body.startIndex..., in: body)
        let matches = tagRE.matches(in: body, range: range)
        var seen = Set<Tag>()
        var ordered: [Tag] = []
        for m in matches {
            let name = (body as NSString).substring(with: m.range(at: 1))
            let tag = Tag(name)
            if !seen.contains(tag) {
                seen.insert(tag)
                ordered.append(tag)
            }
        }
        return ordered
    }
}
