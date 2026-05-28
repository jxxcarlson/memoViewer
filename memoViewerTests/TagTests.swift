import XCTest
@testable import memoViewer

final class TagTests: XCTestCase {
    func test_equality_isCaseInsensitive() {
        XCTAssertEqual(Tag("Scripta"), Tag("scripta"))
        XCTAssertEqual(Tag("To-Do"), Tag("to-do"))
    }

    func test_hash_isCaseInsensitive() {
        let set: Set<Tag> = [Tag("Foo"), Tag("foo"), Tag("FOO")]
        XCTAssertEqual(set.count, 1)
    }

    func test_display_preservesOriginalCase() {
        XCTAssertEqual(Tag("Harlem").display, "Harlem")
        XCTAssertEqual(Tag("scripta").display, "scripta")
    }
}
