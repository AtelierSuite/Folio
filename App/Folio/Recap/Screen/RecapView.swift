import Planner
import SwiftUI

struct RecapView: View {
    @Environment(CalendarStore.self) private var calendarStore
    @Environment(RecapCenter.self) private var recapCenter
    @Environment(\.dismiss) private var dismiss
    let date: Date
    @State private var navigation: CalendarNavigation
    @State private var recap: RecapDay?
    @State private var path: [RecapNoteRoute] = []

    init(date: Date) {
        self.date = date
        _navigation = State(initialValue: CalendarNavigation(selectedDate: date))
    }

    var body: some View {
        NavigationStack(path: $path) {
            CalendarTimelineContainer(
                unit: .day,
                columnsOnScreen: 1,
                initialDate: navigation.selectedDate,
                calendar: navigation.calendar,
                pageStep: .day,
                zoomScope: .day,
                showsDayLabels: false,
                isPinned: true
            ) {
                RecapDayAccessory(date: navigation.selectedDate, recap: recap) { path.append($0) }
            }
            .environment(navigation)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #else
            .navigationTitle(title)
            .navigationSubtitle(subtitle)
            #endif
            .toolbar {
                #if os(iOS)
                ToolbarItem(placement: .topBarLeading) {
                    RecapTitleHeader(title: title, subtitle: subtitle)
                }
                .sharedBackgroundVisibility(.hidden)
                #endif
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
        .task(id: calendarStore.contentRevision) {
            recap = await RecapLoader().day(date)
        }
        #if os(macOS)
        .frame(minWidth: 460, idealWidth: 520, minHeight: 560, idealHeight: 680)
        #endif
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
