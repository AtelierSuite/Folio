import Foundation

extension WidgetSnapshot {
    public func daysWithEvents(in grid: MonthGrid) -> Set<Date> {
        Set(grid.days.filter { day in events.contains { $0.overlaps(day.interval) } }.map(\.date))
    }
}
