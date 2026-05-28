import Foundation

struct MemoFile: Identifiable {
    enum Status: String { case active, archived }

    var id: URL { url }
    let url: URL
    let date: String        // "YYYY-MM-DD" parsed from filename
    let status: Status
    let entries: [Entry]
    let raw: String
}
