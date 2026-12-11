import Planner
import SwiftUI

struct RecapDailyNoteSection: View {
    @Environment(NotesLibrary.self) private var library
    let date: Date
    let onOpenNote: (RecapNoteRoute) -> Void
    @State private var preview: String?
    @State private var isWorking = false
    @State private var errorMessage: String?

    var body: some View {
        let note = library.dailyNote(on: date)
        Section {
            Button {
                Task { await open() }
            } label: {
                if let preview, !preview.isEmpty {
                    Text(preview)
                        .lineLimit(4)
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                } else {
                    Label(String(localized: "DailyNote.Write", table: "Recap"), systemImage: "square.and.pencil")
                }
            }
            .buttonStyle(.borderless)
            .disabled(library.store == nil || isWorking)
            .accessibilityIdentifier("Recap.DailyNote")
        } header: {
            Text(String(localized: "Section.DailyNote", table: "Recap"))
        } footer: {
            if library.store == nil {
                Text(String(localized: "DailyNote.Unavailable", table: "Recap"))
            } else if preview?.isEmpty ?? true {
                Text(String(localized: "DailyNote.Placeholder", table: "Recap"))
            }
        }
        .task(id: note?.url) {
            preview = if let url = note?.url { await library.preview(of: url) } else { nil }
        }
        .notesErrorAlert(message: $errorMessage)
    }

    private func open() async {
        isWorking = true
        defer { isWorking = false }
        do {
            onOpenNote(RecapNoteRoute(url: try await library.createDailyNote(on: date)))
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
