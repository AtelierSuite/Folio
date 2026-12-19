import Planner
import SwiftUI

struct RecapView: View {
    @Environment(CalendarStore.self) private var calendarStore
    @Environment(RecapCenter.self) private var recapCenter
    @Environment(\.dismiss) private var dismiss
    @Environment(NotesLibrary.self) private var library
    let date: Date
    @State private var errorMessage: String?
    @State private var summary: RecapSummary?
    @State private var path: [RecapNoteRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if let summary {
                    let hasNote = library.dailyNote(on: date) != nil
                    if hasNote { dailyNote }
                    RecapHighlights(summary: summary)
                    if !hasNote { dailyNote }
                    RecapOpenRemindersRow(summary: summary, errorMessage: $errorMessage)
                } else {
                    ProgressView()
                }
            }
            #if os(iOS)
            .listStyle(.insetGrouped)
            .listSectionSpacing(.compact)
            #endif
            .calendarPermissionGate()
            .navigationTitle(title)
            .navigationSubtitle(subtitle)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm, action: finish)
                        .accessibilityIdentifier("Recap.Done")
                }
            }
            .navigationDestination(for: RecapNoteRoute.self) { route in
                RecapNoteEditor(url: route.url)
            }
        }
        .undoToastHost()
        .alert(String(localized: "Summary.Error", table: "Recap"), isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {} message: {
            Text(errorMessage ?? "")
        }
        .task(id: calendarStore.contentRevision) {
            let result = await RecapLoader().summary(date)
            if !Task.isCancelled { summary = result }
        }
        #if os(macOS)
        .frame(minWidth: 460, idealWidth: 520, minHeight: 560, idealHeight: 680)
        #endif
    }

    @ViewBuilder private var dailyNote: some View {
        if library.store != nil {
            Section(String(localized: "Daily.Title", table: "LinkedNotes")) {
                RecapDailyNoteRow(date: date) { path.append($0) }
            }
        }
    }

    private var title: String {
        String(localized: "Title", table: "Recap")
    }

    private var subtitle: String {
        date.formatted(.dateTime.weekday(.wide).month(.wide).day())
    }

    private func finish() {
        recapCenter.markReviewed(date)
        dismiss()
    }
}

struct RecapNoteRoute: Hashable {
    let url: URL
}
