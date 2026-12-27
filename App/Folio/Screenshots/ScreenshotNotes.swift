#if DEBUG && ATELIER_SCREENSHOTS && (targetEnvironment(simulator) || os(macOS))
import Planner
import SwiftUI

struct ScreenshotNotes: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    private let notes = ScreenshotSamples.current.notes

    var body: some View {
        if let first = notes.first {
            if sizeClass == .compact {
                NavigationStack { editor(first) }
            } else {
                SidebarSplitView {
                    List(notes, id: \.title, selection: .constant(first.title)) { note in
                        let date = Date.now.addingTimeInterval(-Double(note.minutesAgo) * 60)
                        let name = note.title + ".md"
                        let url = URL(fileURLWithPath: "/ScreenshotNotes", isDirectory: true)
                            .appendingPathComponent(name)
                        let file = NoteFile(url: url, relativePath: name, modifiedDate: date)
                        NoteRowView(file: file, date: date)
                    }
                    .navigationTitle(String(localized: "Tab.Notes", table: "Root"))
                } detail: {
                    editor(first)
                }
            }
        }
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
