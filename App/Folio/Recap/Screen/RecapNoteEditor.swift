import Planner
import SwiftUI

struct RecapNoteEditor: View {
    @Environment(NotesLibrary.self) private var library
    let url: URL
    @State private var session: NoteEditingSession?

    var body: some View {
        content
            .navigationTitle(session?.title ?? url.deletingPathExtension().lastPathComponent)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .task(id: url) {
                let session = NoteEditingSession(url: url, library: library)
                self.session = session
                await session.load()
            }
            .onDisappear {
                guard let session else { return }
                Task {
                    await session.flush()
                    session.close()
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        if let session {
            RecapNoteSessionContent(session: session)
                .noteConflictAlert(for: session)
        } else {
            ProgressView()
        }
    }
}

private struct RecapNoteSessionContent: View {
    @Bindable var session: NoteEditingSession

    var body: some View {
        switch session.state {
        case .loading:
            ProgressView()
        case .ready:
            NoteEditorView(text: $session.text, noteURL: session.url, focusesOnAppear: false)
                .safeAreaInset(edge: .top, spacing: 0) {
                    if let message = session.saveFailureMessage {
                        NoteSaveFailedBanner(message: message, onRetry: session.retrySave)
                    }
                }
        case .failed(let message):
            ContentUnavailableView(
                String(localized: "Detail.LoadFailed.Title", table: "Notes"),
                systemImage: "exclamationmark.triangle",
                description: Text(message)
            )
        }
    }
}
