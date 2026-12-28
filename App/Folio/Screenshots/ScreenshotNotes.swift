#if DEBUG && ATELIER_SCREENSHOTS && (targetEnvironment(simulator) || os(macOS))
import Planner
import SwiftUI

struct ScreenshotNotes: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    private let notes = ScreenshotSamples.current.notes

    var body: some View {
        let notebook = ScreenshotStage.requested == .notebook
        if let first = notebook ? notes.dropFirst().first : notes.first {
            if sizeClass == .compact {
                NavigationStack {
                    if notebook { noteList(selection: nil) } else { editor(first) }
                }
            } else {
                SidebarSplitView {
                    noteList(selection: first.title)
                } detail: {
                    editor(first)
                }
            }
        }
    }

    private func noteList(selection: String?) -> some View {
        List(notes, id: \.title, selection: .constant(selection)) { note in
            let date = Date.now.addingTimeInterval(-Double(note.minutesAgo) * 60)
            let name = note.title + ".md"
            let url = URL(fileURLWithPath: "/ScreenshotNotes", isDirectory: true)
                .appendingPathComponent(name)
            let japanese = Locale.preferredLanguages.first?.hasPrefix("ja") == true
            let folder = note.text.contains("- [") ? (japanese ? "チェックリスト" : "Checklists")
                : (japanese ? "部活" : "Clubs")
            let relativePath = ScreenshotStage.requested == .notebook ? folder + "/" + name : name
            let file = NoteFile(url: url, relativePath: relativePath, modifiedDate: date)
            NoteRowView(file: file, date: date)
        }
        .navigationTitle(String(localized: "Tab.Notes", table: "Root"))
    }

    private func editor(_ note: ScreenshotSamples.SampleNote) -> some View {
        MarkdownEditor(text: .constant(note.text))
            .navigationTitle(note.title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
    }
}
#endif
