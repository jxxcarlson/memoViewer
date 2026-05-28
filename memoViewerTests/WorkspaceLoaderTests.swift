import XCTest
@testable import memoViewer

final class WorkspaceLoaderTests: XCTestCase {
    func makeTempWorkspace() throws -> URL {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("ws-\(UUID().uuidString)")
        let fm = FileManager.default
        try fm.createDirectory(at: root.appendingPathComponent("memos"),
                               withIntermediateDirectories: true)
        try fm.createDirectory(at: root.appendingPathComponent("memos-archive"),
                               withIntermediateDirectories: true)
        return root
    }

    func write(_ name: String, in dir: URL) throws {
        try "# placeholder\n".write(
            to: dir.appendingPathComponent(name),
            atomically: true, encoding: .utf8)
    }

    func test_loader_findsOnlyDatedMarkdown() throws {
        let root = try makeTempWorkspace()
        let memos = root.appendingPathComponent("memos")
        let archive = root.appendingPathComponent("memos-archive")
        try write("2026-05-26.md", in: memos)
        try write("2026-05-27.md", in: memos)
        try write("INDEX.md", in: memos)
        try write("VOICE-MEMOS.md", in: memos)
        try write("2026-05-20.md", in: archive)

        let result = WorkspaceLoader.enumerate(workspaceRoot: root)
        XCTAssertEqual(result.active.count, 2)
        XCTAssertEqual(result.archived.count, 1)
        XCTAssertEqual(result.active.map(\.lastPathComponent).sorted(),
                       ["2026-05-26.md", "2026-05-27.md"])
    }

    func test_loader_ignoresSubdirectories() throws {
        let root = try makeTempWorkspace()
        let memos = root.appendingPathComponent("memos")
        try FileManager.default.createDirectory(
            at: memos.appendingPathComponent("audio-inbox"),
            withIntermediateDirectories: true)
        try write("2026-05-26.md", in: memos)
        let result = WorkspaceLoader.enumerate(workspaceRoot: root)
        XCTAssertEqual(result.active.count, 1)
    }
}
