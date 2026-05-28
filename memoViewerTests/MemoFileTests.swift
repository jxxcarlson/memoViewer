import XCTest
@testable import memoViewer

final class MemoFileTests: XCTestCase {
    func test_entry_init_storesFields() {
        let e = Entry(time: "07:45",
                      topic: "Harlem Chamber Music Society",
                      body: "some body",
                      tags: [Tag("harlem")])
        XCTAssertEqual(e.time, "07:45")
        XCTAssertEqual(e.topic, "Harlem Chamber Music Society")
        XCTAssertEqual(e.tags, [Tag("harlem")])
    }

    func test_memoFile_status_isActiveOrArchived() {
        XCTAssertEqual(MemoFile.Status.active.rawValue, "active")
        XCTAssertEqual(MemoFile.Status.archived.rawValue, "archived")
    }
}
