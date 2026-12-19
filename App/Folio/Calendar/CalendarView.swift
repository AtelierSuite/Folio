import Planner
import SwiftUI

struct CalendarView: View {
    @Environment(CalendarStore.self) var store
    @Environment(SystemTimeObserver.self) private var systemTime
    @Environment(AppRouter.self) private var router
    @AppStorage("Calendar.ViewMode") var mode: CalendarViewMode = .day
    @State var navigation = CalendarNavigation()
    @State private var showsIntelligence = false
    @State var composer: CalendarComposer?
    @State var intervalComposer: CalendarCreationComposer?
    @State var itemRequest: CalendarItemRequest?
    @State var isShowingInbox = false
    @State private var pendingInvitationCount = 0
    @State private var isRecapDue = false

    var body: some View {
        NavigationStack {
            content
                .calendarCreationMenu(calendar: navigation.calendar)
                .calendarPermissionGate()
                .disabled(showsIntelligence)
                .accessibilityHidden(showsIntelligence)
                .overlay {
                    if showsIntelligence, #available(iOS 27, macOS 27, *) {
                        IntelligenceThread(itemRequest: $itemRequest)
                            .transition(.identity)
                    }
                }
                .navigationTitle(navigation.selectedDate.formatted(.dateTime.year().month(.wide)))
                .alternateCalendarSubtitle(for: navigation.selectedDate, in: navigation.calendar)
                #if os(iOS)
                .toolbarTitleDisplayMode(.inlineLarge)
                #endif
                .toolbar {
                    CalendarToolbar(
                        showsIntelligence: $showsIntelligence,
                        mode: $mode,
                        composer: $composer,
                        isShowingInbox: $isShowingInbox,
                        navigation: navigation,
                        pendingInvitationCount: pendingInvitationCount,
                        isRecapDue: isRecapDue
                    )
                }
                .sheet(item: $intervalComposer) { composer in
                    if case .event(let draft) = composer {
                        EventEditorView(newDraft: draft)
                    }
                }
                .sheet(item: $composer) { composer in
                    switch composer {
                    case .newEvent: EventEditorView(initialDate: navigation.selectedDate)
                    case .newReminder: ReminderEditorView(initialDate: navigation.selectedDate)
                    case .newAlarm: StandaloneAlarmComposerView(initialDate: StandaloneAlarm.suggestedFireDate(
                        at: navigation.selectedDate, hasTime: false, now: .now, calendar: navigation.calendar
                    ))
                    }
                }
        }
        .inspector(isPresented: $isShowingInbox) {
            ReminderInboxView(isPresented: $isShowingInbox)
                .inspectorColumnWidth(min: 260, ideal: 320, max: 420)
        }
        .calendarItemSheet(request: $itemRequest)
        .providesAlternateCalendar()
        .providesDayHighlights()
        .environment(navigation)
        .loadsPendingInvitationCount(into: $pendingInvitationCount, from: store)
        .tracksRecapDue(into: $isRecapDue)
        .handlesAppDestinations(show)
        .onChange(of: router.todayRequestCount) {
            navigation.goToToday()
        }
        .onChange(of: systemTime.calendar, initial: true) {
            navigation.adopt(systemTime.calendar)
        }
    }

    /// Swapping the mode's view straight under the toolbar rebuilds it, which closes an open More menu.
    private var content: some View {
        ZStack {
            modeContent
        }
    }

    @ViewBuilder
    private var modeContent: some View {
        switch mode {
        case .list: AgendaView()
        case .day: CalendarDayView()
        case .multiDay: CalendarMultiDayView()
        case .workWeek: CalendarWeekView(isWorkWeek: true)
        case .week: CalendarWeekView(isWorkWeek: false)
        case .month: CalendarMonthView()
        }
    }
}
