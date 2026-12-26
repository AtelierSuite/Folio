import Planner
import SwiftUI

struct NoteSessionView: View {
    @Environment(NotesLibrary.self) private var library
    let session: NoteEditingSession
    let onRename: (URL) -> Void
    let onTrash: (URL) -> Void

    var body: some View {
        NoteSessionContent(
            session: session,
            focusesOnAppear: session.focusesEditorOnOpen,
            loadingLabel: String(localized: "Detail.Loading", table: "Notes")
        )
            .onScreenNote(at: session.url, in: library)
            #if os(iOS)
            .navigationTitle(session.title)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Button {
                        onRename(session.url)
                    } label: {
                        Text(session.title)
                            .font(.headline)
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(String(localized: "Action.Rename", table: "Notes"))
                }
                ToolbarItemGroup {
                    NoteShareLink(session: session)
                    NoteActionsMenu(noteURL: session.url, onTrash: onTrash)
                }
            }
            .noteConflictAlert(for: session)
    }
}
