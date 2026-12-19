import Planner
import SwiftUI

struct EventLinkedNoteButton: View {
    @Environment(NotesLibrary.self) private var library
    @Environment(CalendarStore.self) private var calendarStore
    @Environment(AppRouter.self) private var router
    let event: CalendarEvent
    var onOpen: () -> Void = {}
    @State private var preview = ""
    @State private var isWorking = false
    @State private var errorMessage: String?

    var body: some View {
        let note = library.linkedNote(for: event)
        Button {
            Task { await open() }
        } label: {
            if let note {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: "note.text")
                        .foregroundStyle(.tint)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(note.title)
                            .font(.headline)
                            .foregroundStyle(.primary)
                        if !preview.isEmpty {
                            Text(preview)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(5)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.caption.bold())
                        .foregroundStyle(.tertiary)
                }
                .padding(.vertical, 4)
                .contentShape(.rect)
            } else {
                Label(String(localized: "Event.CreateNote", table: "LinkedNotes"), systemImage: "square.and.pencil")
                    .foregroundStyle(.tint)
            }
        }
        .buttonStyle(.plain)
        .task(id: note?.file) {
            preview = ""
            guard let note else { return }
            let text = await library.preview(of: note.url)
            guard !Task.isCancelled else { return }
            preview = text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        .disabled(library.store == nil || isWorking)
        .accessibilityIdentifier(note != nil ? "LinkedNote.Open" : "LinkedNote.Create")
        .notesErrorAlert(message: $errorMessage)
    }

    private func open() async {
        isWorking = true
        defer { isWorking = false }
        do {
            onOpen()
            try await LinkedNoteActions(library: library, calendarStore: calendarStore, router: router)
                .openNote(for: event)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
