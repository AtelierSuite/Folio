import Foundation

extension SearchIndexer {
    /// EventKit doesn't say what changed, so the whole range is fetched again and only
    /// the events and reminders that differ from the index are re-tokenized.
    public func reindexCalendar() async {
        guard isActive else { return }
        calendarReindexGeneration += 1
        let generation = calendarReindexGeneration
        await perform(
            shouldRun: { [weak self] in
                guard let self else { return false }
                return self.calendarReindexGeneration == generation
            },
            work: { [source, catalog, indexedInterval] in
                let documents = await Self.buildCalendarDocuments(source: source, interval: indexedInterval)
                guard !Task.isCancelled else { return }
                await catalog.replaceCalendarItems(with: documents)
            }
        )
    }

    @concurrent
    private static func buildCalendarDocuments(
        source: any CalendarDataSource,
        interval: DateInterval
    ) async -> [SearchDocument] {
        async let events = source.events(in: interval)
        async let reminders = source.reminders(completedIn: interval)
        return await events.map(SearchDocument.init(event:))
            + reminders.map(SearchDocument.init(reminder:))
    }

    /// Only notes that are new or modified since they were last indexed are read again.
    public func updateNotes(_ files: [NoteFile]) async {
        guard isActive else { return }
        await perform(work: { [catalog] in
            let changedFiles = await catalog.notesNeedingIndexing(in: files)
            let documents = await Self.readDocuments(for: changedFiles)
            await catalog.replaceNotes(listed: files, indexing: documents)
        })
    }

    @concurrent
    private static func readDocuments(for files: [NoteFile]) async -> [SearchDocument] {
        var documents: [SearchDocument] = []
        for file in files {
            let text = file.isDownloaded
                ? try? await FileCoordination.read(at: file.url) { try String(contentsOf: $0, encoding: .utf8) }
                : nil
            documents.append(SearchDocument(note: file, text: text))
        }
        return documents
    }
}
