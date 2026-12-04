import Foundation

extension CalendarStore {
    public func reloadFocusFilter() {
        let filter = focusFilterStorage.activeFilter
        guard filter != focusFilter else { return }
        focusFilter = filter
        contentRevision += 1
    }

    func isShownInFocus(_ event: CalendarEvent) -> Bool {
        isShown(event) && focusFilter.showsEvent(inCalendar: event.calendarIdentifier)
    }
}
