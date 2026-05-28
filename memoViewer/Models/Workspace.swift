import Foundation

struct Workspace: Codable, Identifiable, Equatable {
    var id: String { rootPath }
    let name: String
    let rootPath: String       // display-only; bookmark is the real handle
    let bookmark: Data         // security-scoped bookmark
}
