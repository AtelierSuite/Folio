import Planner
import SwiftUI

struct NoteEditorView: View {
    @Environment(NotesLibrary.self) private var library
    @Bindable var session: NoteEditingSession
    let focusesOnAppear: Bool

    var body: some View {
        MarkdownEditor(
            text: $session.text,
            baseURL: session.url.deletingLastPathComponent(),
            focusesOnAppear: focusesOnAppear,
            imageAttacher: MarkdownImageAttacher { data, fileName in
                try await library.addAsset(data, named: fileName, for: session.url)
            },
            onAppearWithController: { controller in
                session.hasPendingInput = { [weak controller] in controller?.hasPendingInput ?? false }
            }
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
