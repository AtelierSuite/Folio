import Planner
import SwiftUI

struct RecapDailyNoteRow: View {
    @Environment(NotesLibrary.self) private var library
    let date: Date
    let onOpenNote: (RecapNoteRoute) -> Void
    @State private var preview = ""
    @State private var isWorking = false
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if let note = library.dailyNote(on: date) {
                Button {
                    onOpenNote(RecapNoteRoute(url: note.url))
                } label: {
                    Text(preview.isEmpty ? String(localized: "Daily.Open", table: "LinkedNotes") : preview)
                        .lineLimit(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .task(id: note.file) {
                    preview = await library.preview(of: note.url)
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
