import Foundation

struct AgentNoteResult: Encodable {
    let id: String
    let title: String
    let modified: String
    let tags: [String]
    let text: String?

    init(_ entity: NoteEntity, text: String? = nil, calendar: Calendar) {
        id = entity.id
        title = entity.title
        modified = AgentDate.text(for: entity.modifiedDate, hasTime: true, calendar: calendar)
        tags = entity.tags
        self.text = text
    }
}
