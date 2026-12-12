import Planner
import SwiftUI

struct SearchView: View {
    @Environment(SearchIndexer.self) private var indexer
    @Environment(CalendarStore.self) private var store
    @Environment(NotesLibrary.self) private var library
    @Environment(AppRouter.self) private var router
    @State private var filters = SearchFilters()
    @State private var groups: [SearchResultGroup] = []
    @State private var snippets: [String: String] = [:]
    @State private var searchedFilters: SearchFilters?
    @State private var isSearchPresented = false

    var body: some View {
        NavigationStack {
            SearchContent(
                filters: filters,
                searchedFilters: searchedFilters,
                groups: groups,
                snippets: snippets,
                isIndexing: indexer.isIndexing,
                onOpen: { router.open($0.destination) }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(spacing: 0) {
                    SearchFilterBar(filters: $filters)
                    SearchPermissionBanner()
                }
                .background(.bar)
            }
            .navigationTitle(String(localized: "Title", table: "Search"))
            .searchable(
                text: $filters.text,
                isPresented: $isSearchPresented,
                placement: Self.searchFieldPlacement,
                prompt: String(localized: "Prompt", table: "Search")
            )
        }
        .task {
            await library.start()
            await indexer.activate()
            await indexer.updateNotes(library.notes)
        }
        .onChange(of: router.searchFocusRequestCount) {
            isSearchPresented = true
        }
        .task(id: request) {
            await search()
        }
    }

    /// The filter bar inset otherwise makes the navigation bar hide the search field until the list scrolls.
    private static var searchFieldPlacement: SearchFieldPlacement {
        #if os(iOS)
        .navigationBarDrawer(displayMode: .always)
        #else
        .automatic
        #endif
    }

    private var request: SearchRequest {
        SearchRequest(
            filters: filters,
            hidden: store.hiddenCalendarIdentifiers,
            revision: indexer.revision,
            contentRevision: store.contentRevision
        )
    }

    private func search() async {
        let currentFilters = filters
        if searchedFilters?.text != currentFilters.text {
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
        }
        let documents = await indexer.search(currentFilters.query(hiding: store.hiddenCalendarIdentifiers))
        guard !Task.isCancelled else { return }
        let visibleDocuments = documents.filter { !store.isPendingRemoval($0) }
        let prepared = await Self.prepareResults(
            documents: visibleDocuments,
            queryText: currentFilters.text,
            calendar: .current
        )
        guard !Task.isCancelled else { return }
        groups = prepared.groups
        snippets = prepared.snippets
        searchedFilters = currentFilters
    }

    @concurrent
    private nonisolated static func prepareResults(
        documents: [SearchDocument],
        queryText: String,
        calendar: Calendar
    ) async -> PreparedSearchResults {
        let groups = SearchResultGroup.grouped(documents, calendar: calendar)
        var snippets: [String: String] = [:]
        if !queryText.isEmpty {
            snippets.reserveCapacity(documents.count)
            for document in documents {
                if let snippet = document.snippet(matching: queryText) {
                    snippets[document.id] = snippet
                }
            }
        }
        return PreparedSearchResults(groups: groups, snippets: snippets)
    }

    private nonisolated struct PreparedSearchResults: Sendable {
        let groups: [SearchResultGroup]
        let snippets: [String: String]
    }
}

private struct SearchRequest: Hashable {
    let filters: SearchFilters
    let hidden: Set<String>
    let revision: Int
    let contentRevision: Int
}
