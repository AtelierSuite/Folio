import Planner
import SwiftUI

struct LocationPickerSheet<Header: View>: View {
    var title = String(localized: "Field.Location", table: "EventEditor")
    var prompt = String(localized: "Location.SearchPrompt", table: "EventEditor")
    /// Prefills the search when free text is allowed, and decides whether removal is offered.
    var selection: EventLocation?
    var offersSavedLocations = true
    /// Offers the typed text as a location of its own.
    var allowsText = true
    var allowsRemoval = true
    /// Leaves out anything without a coordinate, for choices that need a place on the map.
    var requiresCoordinate = false
    let choose: (EventLocation?) -> Void
    @ViewBuilder var header: () -> Header

    @Environment(\.dismiss) private var dismiss
    @State private var search = LocationSearch()
    @State private var isResolving = false
    @State private var hasResolvingFailed = false
    @State private var savedLocations = EventLocationSettings().savedLocations
    @FocusState private var isSearchFocused: Bool

    private var trimmedQuery: String {
        search.query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isUntouched: Bool {
        trimmedQuery.isEmpty || trimmedQuery == selection?.title
    }

    private var matchingSavedLocations: [SavedLocation] {
        guard offersSavedLocations else { return [] }
        let usable = requiresCoordinate ? savedLocations.filter { $0.location.coordinate != nil } : savedLocations
        return isUntouched ? usable : usable.filter { $0.matches(trimmedQuery) }
    }

    private var showsHeader: Bool {
        Header.self != EmptyView.self && trimmedQuery.isEmpty
    }

    private var isAwaitingQuery: Bool {
        trimmedQuery.isEmpty && matchingSavedLocations.isEmpty && !showsHeader
    }

    private var hasNoResults: Bool {
        !trimmedQuery.isEmpty && search.suggestions.isEmpty && !search.isSearching && matchingSavedLocations.isEmpty
    }

    var body: some View {
        SettingsSheet(title: title, closeRole: .cancel) {
            results
                #if os(macOS)
                .settingsSheetSearchable(text: $search.query, prompt: prompt)
                #else
                .searchable(text: $search.query, placement: .automatic, prompt: prompt)
                .searchFocused($isSearchFocused)
                #endif
        } footer: {
            Group {
                removeButton
                useTextButton
            }
            .disabled(isResolving)
        }
        .onAppear {
            if allowsText {
                search.query = selection?.title ?? ""
            }
        }
        .task {
            isSearchFocused = true
        }
        .alert(String(localized: "Location.NotFound.Title", table: "EventEditor"), isPresented: $hasResolvingFailed) {
            Button(role: .cancel) {}
        } message: {
            Text(String(localized: "Location.NotFound.Message", table: "EventEditor"))
        }
    }

    @ViewBuilder
    private var useTextButton: some View {
        if allowsText && !trimmedQuery.isEmpty {
            Button(String(localized: "Location.UseText", table: "EventEditor")) {
                finish(with: EventLocation(title: trimmedQuery))
            }
        }
    }

    @ViewBuilder
    private var removeButton: some View {
        if allowsRemoval && selection != nil {
            Button(String(localized: "Location.Remove", table: "EventEditor"), role: .destructive) {
                finish(with: nil)
            }
        }
    }

    private var results: some View {
        List {
            if showsHeader {
                header()
            }
            if !matchingSavedLocations.isEmpty {
                Section(String(localized: "Saved.Header", table: "Locations")) {
                    ForEach(matchingSavedLocations) { saved in
                        LocationChoiceRow(
                            title: saved.name,
                            subtitle: saved.summary,
                            systemImage: "star.fill",
                            color: .orange
                        ) {
                            finish(with: saved.location)
                        }
                    }
                }
            }
            #if !os(macOS)
            useTextButton
            #endif
            ForEach(search.suggestions) { suggestion in
                LocationSuggestionRow(suggestion: suggestion, search: search) {
                    Task { await resolve(suggestion) }
                }
            }
            #if !os(macOS)
            removeButton
            #endif
        }
        .disabled(isResolving)
        .overlay {
            if isResolving {
                ProgressView()
            } else if isAwaitingQuery {
                ContentUnavailableView(
                    String(localized: "Location.Empty.Title", table: "EventEditor"),
                    systemImage: "map",
                    description: Text(String(localized: "Location.Empty.Description", table: "EventEditor"))
                )
            } else if hasNoResults {
                ContentUnavailableView.search(text: trimmedQuery)
            }
        }
    }

    private func resolve(_ suggestion: LocationSearchSuggestion) async {
        isResolving = true
        defer { isResolving = false }
        let resolved = try? await search.location(for: suggestion)
        if requiresCoordinate && resolved?.coordinate == nil {
            hasResolvingFailed = true
            return
        }
        finish(with: resolved ?? EventLocation(title: suggestion.title, address: suggestion.subtitle))
    }

    private func finish(with location: EventLocation?) {
        choose(location)
        dismiss()
    }
}

extension LocationPickerSheet where Header == EmptyView {
    init(location: Binding<EventLocation?>, offersSavedLocations: Bool = true) {
        self.init(selection: location.wrappedValue, offersSavedLocations: offersSavedLocations) {
            location.wrappedValue = $0
        } header: {
            EmptyView()
        }
    }
}
