import Planner
import SwiftUI

struct RecapEventsSection: View {
    let recap: RecapDay
    let onOpenNote: (RecapNoteRoute) -> Void

    var body: some View {
        Section {
            if recap.events.isEmpty {
                Text(String(localized: "Events.Empty", table: "Recap"))
                    .foregroundStyle(.secondary)
            }
            ForEach(recap.events) { event in
                RecapEventRow(event: event, onOpenNote: onOpenNote)
            }
        } header: {
            Text(String(localized: "Section.Events", table: "Recap"))
        }
    }
}

struct RecapEventRow: View {
    @Environment(NotesLibrary.self) private var library
    @Environment(CalendarStore.self) private var calendarStore
    let event: CalendarEvent
    let onOpenNote: (RecapNoteRoute) -> Void
    @State private var preview: String?
    @State private var isWorking = false
    @State private var errorMessage: String?

    var body: some View {
        let note = library.linkedNote(for: event)
        Button {
            Task { await openNote() }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    AgendaEventRow(event: event)
                    Image(systemName: note == nil ? "square.and.pencil" : "note.text")
                        .foregroundStyle(note == nil ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                        .accessibilityLabel(note == nil
                            ? String(localized: "Events.AddNote", table: "Recap")
                            : String(localized: "Events.OpenNote", table: "Recap"))
                }
                if let preview, !preview.isEmpty {
                    Text(preview)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(library.store == nil || isWorking)
        .task(id: note?.url) {
            preview = if let url = note?.url { await library.preview(of: url) } else { nil }
        }
        .notesErrorAlert(message: $errorMessage)
    }

    private func openNote() async {
        isWorking = true
        defer { isWorking = false }
        do {
            let url = try await LinkedNoteActions.noteURL(for: event, library: library, calendarStore: calendarStore)
            onOpenNote(RecapNoteRoute(url: url))
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
