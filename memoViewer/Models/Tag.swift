import Foundation

/// A memo tag. Case-insensitive for equality / hashing,
/// original case preserved for display.
struct Tag: Hashable {
    let display: String
    private let normalized: String

    init(_ value: String) {
        self.display = value
        self.normalized = value.lowercased()
    }

    static func == (lhs: Tag, rhs: Tag) -> Bool {
        lhs.normalized == rhs.normalized
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(normalized)
    }
}
