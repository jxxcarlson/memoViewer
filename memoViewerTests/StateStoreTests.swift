import XCTest
@testable import memoViewer

final class StateStoreTests: XCTestCase {
    func tempStateFile() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("memoViewer-state-\(UUID().uuidString).json")
    }

    func test_roundTrip_workspaces() throws {
        let url = tempStateFile()
        let store = StateStore(fileURL: url)
        let ws = Workspace(name: "Notes",
                           rootPath: "/tmp/notes",
                           bookmark: Data([1,2,3]))
        try store.save([ws])

        let loaded = try store.load()
        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded.first?.name, "Notes")
        XCTAssertEqual(loaded.first?.rootPath, "/tmp/notes")
        XCTAssertEqual(loaded.first?.bookmark, Data([1,2,3]))
    }

    func test_load_returnsEmptyOnMissingFile() throws {
        let store = StateStore(fileURL: tempStateFile())
        XCTAssertEqual(try store.load(), [])
    }
}
