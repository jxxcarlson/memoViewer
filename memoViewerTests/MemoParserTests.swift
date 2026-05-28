import XCTest
@testable import memoViewer

final class MemoParserTests: XCTestCase {
    private func loadFixture(_ name: String) throws -> String {
        // With PBXFileSystemSynchronizedRootGroup, files under memoViewerTests/Fixtures/
        // get copied to the test bundle's Resources/ root (not under a Fixtures/
        // subdirectory). subdirectory: nil is the correct lookup here.
        let url = Bundle(for: type(of: self))
            .url(forResource: name, withExtension: "md")!
        return try String(contentsOf: url, encoding: .utf8)
    }

    func test_parse_splitsEntries() throws {
        let raw = try loadFixture("sample-2026-05-26")
        let entries = MemoParser.parse(raw)
        XCTAssertEqual(entries.count, 3)
    }

    func test_parse_normalizesTime() throws {
        let raw = try loadFixture("sample-2026-05-26")
        let entries = MemoParser.parse(raw)
        XCTAssertEqual(entries[0].time, "07:45")     // zero-padded
        XCTAssertEqual(entries[1].time, "04:55")
        XCTAssertEqual(entries[2].time, "05:01")
    }

    func test_parse_acceptsCommaAndEmDashSeparators() throws {
        let raw = try loadFixture("sample-2026-05-26")
        let entries = MemoParser.parse(raw)
        XCTAssertEqual(entries[0].topic, "Harlem Chamber Music Society")
        XCTAssertEqual(entries[1].topic, "To do by Thursday 5pm")
    }

    func test_parse_extractsTags() throws {
        let raw = try loadFixture("sample-2026-05-26")
        let entries = MemoParser.parse(raw)
        XCTAssertEqual(entries[0].tags, [Tag("Harlem")])
        XCTAssertEqual(entries[1].tags, [Tag("to-do"), Tag("scripta")])
        XCTAssertEqual(entries[2].tags, [])
    }

    func test_parse_emptyTopicAllowed() {
        let raw = "# 2026-05-26\n\n## 09:00\nbody\n"
        let entries = MemoParser.parse(raw)
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].topic, "")
    }

    func test_renderNewEntryHeader_usesEmDashAndZeroPadHour() {
        XCTAssertEqual(MemoParser.renderHeader(time: "07:45", topic: "Foo"),
                       "## 07:45 — Foo")
        XCTAssertEqual(MemoParser.renderHeader(time: "09:00", topic: ""),
                       "## 09:00 — Memo")
    }
}
