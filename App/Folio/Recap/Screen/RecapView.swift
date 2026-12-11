import Planner
import SwiftUI

struct RecapView: View {
    @Environment(CalendarStore.self) private var calendarStore
    @Environment(RecapCenter.self) private var recapCenter
    @Environment(\.dismiss) private var dismiss
    let date: Date
    @State private var recap: RecapDay?
    @State private var path: [RecapNoteRoute] = []
    @State private var editingReminder: ReminderItem?

    var body: some View {
        NavigationStack(path: $path) {
            content
                .navigationTitle(String(localized: "Title", table: "Recap"))
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(String(localized: "Action.Done", table: "Recap"), role: .confirm, action: finish)
                            .accessibilityIdentifier("Recap.Done")
                    }
                }
                .navigationDestination(for: RecapNoteRoute.self) { route in
                    RecapNoteEditor(url: route.url)
                }
        }
        .undoToastHost()
        .task(id: calendarStore.contentRevision) {
            recap = await RecapLoader().day(date)
        }
        .sheet(item: $editingReminder) { reminder in
            ReminderEditorView(reminder: reminder)
        }
        #if os(macOS)
        .frame(minWidth: 460, idealWidth: 520, minHeight: 560, idealHeight: 680)
        #endif
    }

    @ViewBuilder
    private var content: some View {
        if let recap {
            List {
                RecapSummaryHeader(recap: recap)
                RecapRemindersSection(recap: recap) { editingReminder = $0 }
                RecapEventsSection(recap: recap) { path.append($0) }
                RecapDailyNoteSection(date: recap.day.start) { path.append($0) }
                RecapNextDaySection(recap: recap)
            }
            #if os(macOS)
            .listStyle(.inset)
            #endif
        } else {
            ProgressView(String(localized: "Loading", table: "Recap"))
        }
    }

    private func finish() {
        recapCenter.markReviewed(date)
        dismiss()
    }
}

struct RecapNoteRoute: Hashable {
    let url: URL
}
