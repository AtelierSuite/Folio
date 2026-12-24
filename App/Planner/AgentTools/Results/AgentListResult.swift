import Foundation

struct AgentListResult<Item: Encodable>: Encodable {
    let items: [Item]
    let total: Int

    init(_ all: [Item], limit: Int?) {
        items = Array(all.prefix(min(max(limit ?? 100, 1), 500)))
        total = all.count
    }
}

struct AgentDeletionResult: Encodable {
    let deleted: String
}

struct AgentOptionalNoteResult: Encodable {
    let note: AgentNoteResult?
}
