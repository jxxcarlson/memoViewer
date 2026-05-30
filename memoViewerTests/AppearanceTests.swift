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

    @MainActor
    func test_appState_appearance_persists() throws {
        let suiteName = "test-appearance-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // Use a temp StateStore so we don't touch the real ~/Library state.
        let storeURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("appearance-state-\(UUID().uuidString).json")
        let store = StateStore(fileURL: storeURL)

        let a = AppState(store: store, defaults: defaults)
        XCTAssertEqual(a.appearance, .system, "default should be .system")

        a.appearance = .dark

        let b = AppState(store: store, defaults: defaults)
        XCTAssertEqual(b.appearance, .dark, "second instance should read back what first wrote")
    }

    @MainActor
    func test_appState_appearance_malformedValue_fallsBackToSystem() {
        let suiteName = "test-appearance-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set("bogus", forKey: "appearance")

        let storeURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("appearance-state-\(UUID().uuidString).json")
        let a = AppState(store: StateStore(fileURL: storeURL), defaults: defaults)
        XCTAssertEqual(a.appearance, .system)
    }
}
