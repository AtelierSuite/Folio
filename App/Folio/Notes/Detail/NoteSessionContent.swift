import Planner
import SwiftUI

struct NoteSessionContent: View {
    let session: NoteEditingSession
    let focusesOnAppear: Bool
    var loadingLabel: String?

    var body: some View {
        switch session.state {
        case .loading:
            if let loadingLabel {
                ProgressView(loadingLabel)
            } else {
                ProgressView()
            }
        case .ready:
            NoteEditorView(session: session, focusesOnAppear: focusesOnAppear)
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
