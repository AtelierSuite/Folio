import Foundation

struct AgentListResult<Item: Encodable>: Encodable {
    let items: [Item]
    let total: Int

    /// Only turns the elements it returns into results.
    init<Element>(_ all: [Element], limit: Int?, _ result: (Element) -> Item) {
        items = all.prefix(min(max(limit ?? 100, 1), 500)).map(result)
        total = all.count
    }
}

struct AgentDeletionResult: Encodable {
    let deleted: String
}

struct AgentOptionalNoteResult: Encodable {
    let note: AgentNoteResult?
}
