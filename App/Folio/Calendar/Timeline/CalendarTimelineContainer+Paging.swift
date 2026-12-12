import Planner
import SwiftUI

/// Keeps the horizontal scroll position and `CalendarNavigation` in step: scrolling moves the
/// selected date (and with it the title), and the toolbar, Today and edge paging scroll the pages.
extension CalendarTimelineContainer {
    var columnsOnScreen: Int {
        requestedColumnsOnScreen ?? max(strip.daysPerPage, 1)
    }

    var scrolledPage: Date? {
        position.viewID(type: Date.self)
    }

    var scrollSync: some ViewModifier {
        TimelineScrollSyncModifier(
            position: $position,
            unit: unit,
            columnsOnScreen: requestedColumnsOnScreen,
            onSelectedDateChange: scrollToSelectedDate,
            onScrolledPageChange: followScrollWhileScrolling,
            onStripKeyChange: rebuildStrip
        )
    }

    static func strip(
        unit: TimelineStrip.Unit, columnsOnScreen: Int?, around date: Date, calendar: Calendar, isPinned: Bool
    ) -> TimelineStrip {
        let radius = isPinned ? 0 : unit.pagesByDay ? 21 * max(columnsOnScreen ?? 1, 1) : 8
        return TimelineStrip(unit: unit, around: date, window: SlidingPageWindow(radius: radius), calendar: calendar)
    }

    func handleScrollPhase(_ phase: ScrollPhase) {
        scrollPhase = phase
        guard phase == .idle else { return }
        followScroll()
        recenterIfNeeded()
        if let scrolledPage { settledPage = scrolledPage }
    }

    private func followScrollWhileScrolling() {
        guard scrollPhase == .interacting || scrollPhase == .decelerating else { return }
        followScroll()
    }

    private func followScroll() {
        guard let scrolledPage else { return }
        let date = alignsToWeek
            ? dateKeepingWeekday(navigation.selectedDate)
            : strip.date(navigation.selectedDate, movedToPage: scrolledPage)
        if date != navigation.selectedDate {
            navigation.show(date)
        }
    }

    private func scrollToSelectedDate() {
        guard scrollPhase != .interacting, !isSelectedDateShownInWeek else { return }
        let target = pageToShow(navigation.selectedDate)
        guard target != scrolledPage else { return }
        guard strip.index(ofPage: target) != nil else {
            strip = strip.recentered(on: target)
            relayout()
            position.scrollTo(id: target, anchor: .leading)
            settledPage = target
            return
        }
        withAnimation(reduceMotion ? nil : .snappy) {
            position.scrollTo(id: target, anchor: .leading)
        }
        if reduceMotion { settledPage = target }
    }

    /// Slides the window while nothing is moving. The page in view keeps its identity, so it stays put.
    private func recenterIfNeeded() {
        guard let scrolledPage, strip.needsRecentering(on: scrolledPage) else { return }
        strip = strip.recentered(on: scrolledPage)
        relayout()
        position.scrollTo(id: scrolledPage, anchor: .leading)
    }

    private func rebuildStrip() {
        let date = navigation.selectedDate
        strip = Self.strip(
            unit: unit, columnsOnScreen: requestedColumnsOnScreen, around: date, calendar: navigation.calendar,
            isPinned: isPinned
        )
        relayout()
        let page = pageToShow(date)
        position.scrollTo(id: page, anchor: .leading)
        settledPage = page
    }

    private func pageToShow(_ date: Date) -> Date {
        alignsToWeek ? strip.weekStartPage(containing: date) : strip.pageStart(containing: date)
    }

    private var shownPages: ArraySlice<Date> {
        guard let scrolledPage, let index = strip.index(ofPage: scrolledPage) else { return [] }
        return strip.pages[index..<min(index + columnsOnScreen, strip.pages.count)]
    }

    /// A week scrolled part way stays put while the selected day is on screen.
    private var isSelectedDateShownInWeek: Bool {
        alignsToWeek && shownPages.contains(strip.pageStart(containing: navigation.selectedDate))
    }

    /// The day on screen with the selected day's weekday, so scrolling a week keeps the day of the week.
    private func dateKeepingWeekday(_ date: Date) -> Date {
        guard !isSelectedDateShownInWeek, let scrolledPage else { return date }
        let weekday = strip.calendar.component(.weekday, from: date)
        return shownPages.first { strip.calendar.component(.weekday, from: $0) == weekday } ?? scrolledPage
    }
}

struct StripKey: Equatable {
    let unit: TimelineStrip.Unit
    let columnsOnScreen: Int?
    let calendar: Calendar
}

struct TimelineScrollSyncModifier: ViewModifier {
    @Environment(CalendarNavigation.self) private var navigation
    @Binding var position: ScrollPosition
    let unit: TimelineStrip.Unit
    let columnsOnScreen: Int?
    let onSelectedDateChange: () -> Void
    let onScrolledPageChange: () -> Void
    let onStripKeyChange: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: navigation.selectedDate) { onSelectedDateChange() }
            .onChange(of: position.viewID(type: Date.self)) { onScrolledPageChange() }
            .onChange(of: StripKey(unit: unit, columnsOnScreen: columnsOnScreen, calendar: navigation.calendar)) {
                onStripKeyChange()
            }
    }
}
