import XCTest
import SwiftUI
@testable import memoViewer

final class AppearanceTests: XCTestCase {
    func test_colorScheme_systemIsNil() {
        XCTAssertNil(Appearance.system.colorScheme)
    }

    func test_colorScheme_lightIsLight() {
        XCTAssertEqual(Appearance.light.colorScheme, .light)
    }

    func test_colorScheme_darkIsDark() {
        XCTAssertEqual(Appearance.dark.colorScheme, .dark)
    }

    func test_displayName_humanReadable() {
        XCTAssertEqual(Appearance.system.displayName, "System")
        XCTAssertEqual(Appearance.light.displayName,  "Light")
        XCTAssertEqual(Appearance.dark.displayName,   "Dark")
    }

    func test_iconName_isAnSFSymbol() {
        XCTAssertEqual(Appearance.system.iconName, "circle.lefthalf.filled")
        XCTAssertEqual(Appearance.light.iconName,  "sun.max")
        XCTAssertEqual(Appearance.dark.iconName,   "moon")
    }

    func test_rawValue_stable() {
        XCTAssertEqual(Appearance.system.rawValue, "system")
        XCTAssertEqual(Appearance.light.rawValue,  "light")
        XCTAssertEqual(Appearance.dark.rawValue,   "dark")
    }

    func test_allCases_ordered() {
        XCTAssertEqual(Appearance.allCases, [.system, .light, .dark])
    }
}
