import Foundation

struct Entry: Identifiable, Equatable {
    let id = UUID()
    let time: String       // "HH:MM"
    let topic: String      // "" allowed; UI substitutes "Memo"
    let body: String       // markdown
    let tags: [Tag]

    static func == (lhs: Entry, rhs: Entry) -> Bool {
        lhs.time == rhs.time && lhs.topic == rhs.topic &&
        lhs.body == rhs.body && lhs.tags == rhs.tags
    }
}
