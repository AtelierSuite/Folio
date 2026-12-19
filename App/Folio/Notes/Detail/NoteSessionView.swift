import Planner
import SwiftUI

struct NoteSessionView: View {
    @Environment(NotesLibrary.self) private var library
    @Bindable var session: NoteEditingSession
    let onRename: (URL) -> Void
    let onTrash: (URL) -> Void

    var body: some View {
        content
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
            .alert(
                String(localized: "Conflict.Title", table: "Notes"),
                isPresented: isShowingConflict
            ) {
                Button(String(localized: "Action.OK", table: "Notes")) {}
            } message: {
                Text(String(localized: "Conflict.Message", table: "Notes"))
            }
    }

    @ViewBuilder
    private var content: some View {
        switch session.state {
        case .loading:
            ProgressView(String(localized: "Detail.Loading", table: "Notes"))
        case .ready:
            NoteEditorView(text: $session.text, noteURL: session.url, focusesOnAppear: session.focusesEditorOnOpen)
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

    private var isShowingConflict: Binding<Bool> {
        Binding(
            get: { session.conflictedCopyURL != nil },
            set: { isPresented in
                if !isPresented {
                    session.conflictedCopyURL = nil
                }
            }
        )
    }
}
