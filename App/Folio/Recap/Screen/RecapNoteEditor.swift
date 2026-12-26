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
            NoteSessionContent(session: session, focusesOnAppear: false)
                .noteConflictAlert(for: session)
        } else {
            ProgressView()
        }
    }
}
