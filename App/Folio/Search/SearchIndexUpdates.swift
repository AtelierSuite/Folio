import Planner
import SwiftUI

extension View {
    /// Keeps the search index in step with calendar and note changes once search has been used.
    func updatesSearchIndex() -> some View {
        modifier(SearchIndexUpdates())
    }
}

private struct SearchIndexUpdates: ViewModifier {
    @Environment(SearchIndexer.self) private var indexer
    @Environment(CalendarStore.self) private var store
    @Environment(NotesLibrary.self) private var library

    func body(content: Content) -> some View {
        content
            .task(id: store.eventKitRevision) {
                await indexer.reindexCalendar()
            }
            .task(id: library.notes) {
                try? await Task.sleep(for: .milliseconds(200))
                guard !Task.isCancelled else { return }
                await indexer.updateNotes(library.notes)
            }
    }
}
