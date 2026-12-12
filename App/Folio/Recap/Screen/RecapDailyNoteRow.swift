import Planner
import SwiftUI

struct RecapDailyNoteRow: View {
    @Environment(NotesLibrary.self) private var library
    let date: Date
    let onOpenNote: (RecapNoteRoute) -> Void
    @State private var isWorking = false
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if let note = library.dailyNote(on: date) {
                DailyNotePreview(note: note) {
                    onOpenNote(RecapNoteRoute(url: note.url))
                }
            } else {
                Button {
                    Task { await create() }
                } label: {
                    Label(String(localized: "DailyNote.Write", table: "Recap"), systemImage: "square.and.pencil")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.borderless)
            }
        }
        .disabled(library.store == nil || isWorking)
        .accessibilityIdentifier("Recap.DailyNote")
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .notesErrorAlert(message: $errorMessage)
    }

    private func create() async {
        isWorking = true
        defer { isWorking = false }
        do {
            onOpenNote(RecapNoteRoute(url: try await library.createDailyNote(on: date)))
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
