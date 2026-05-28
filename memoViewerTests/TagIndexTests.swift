import XCTest
@testable import memoViewer

final class TagIndexTests: XCTestCase {
    func test_tagIndex_countsAndGroupsEntries() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("ws-\(UUID().uuidString)")
        let memos = root.appendingPathComponent("memos")
        let archive = root.appendingPathComponent("memos-archive")
        try fm.createDirectory(at: memos, withIntermediateDirectories: true)
        try fm.createDirectory(at: archive, withIntermediateDirectories: true)

        let a = """
        # 2026-05-26

        ## 07:45 — One
        tag:scripta tag:harlem

        ## 08:00 — Two
        tag:Scripta notes
        """
        let b = """
        # 2026-05-20

        ## 09:00 — Three
        tag:harlem
        """
        try a.write(to: memos.appendingPathComponent("2026-05-26.md"),
                    atomically: true, encoding: .utf8)
        try b.write(to: archive.appendingPathComponent("2026-05-20.md"),
                    atomically: true, encoding: .utf8)

        let idx = WorkspaceLoader.tagIndex(workspaceRoot: root)

        XCTAssertEqual(idx.counts[Tag("scripta")], 2)
        XCTAssertEqual(idx.counts[Tag("harlem")], 2)
        XCTAssertEqual(idx.entries[Tag("scripta")]?.count, 2)
        XCTAssertEqual(idx.entries[Tag("harlem")]?.count, 2)
    }
}
