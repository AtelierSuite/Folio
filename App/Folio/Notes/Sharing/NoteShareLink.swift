import Planner
import SwiftUI
import UniformTypeIdentifiers

struct NoteShareLink: View {
    let session: NoteEditingSession

    var body: some View {
        ShareLink(
            item: ShareableNoteText { session.text },
            subject: Text(session.title),
            preview: SharePreview(session.title)
        ) {
            Label(String(localized: "Action.Share", table: "Notes"), systemImage: "square.and.arrow.up")
        }
    }
}

private nonisolated struct ShareableNoteText: Transferable {
    let readText: @MainActor @Sendable () -> String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .utf8PlainText) { item in
            let text = await item.readText()
            return Data(MarkdownNoteFile.shareableMarkdown(from: text).utf8)
        }
    }
}
