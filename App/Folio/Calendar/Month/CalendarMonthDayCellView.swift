import Planner
import SwiftUI

struct CalendarMonthDayCellView: View {
    let day: MonthDay
    let items: [MonthDayItem]
    let calendar: Calendar
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .top, spacing: 2) {
                CalendarMonthDayNumberView(day: day, calendar: calendar, isToday: calendar.isDateInToday(day.date))
                AlternateCalendarDayLabel(date: day.date)
                    .padding(.top, 3)
                Spacer(minLength: 0)
                CalendarMonthWeatherSlot(date: day.date)
            }
            .allowsHitTesting(false)
            Color.clear
                .anchorPreference(key: CalendarMonthItemAreasKey.self, value: .bounds) { [day.date: $0] }
        }
        .padding(.horizontal, CalendarMonthItemAreas.cellInset)
        .padding(.vertical, 3)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(isSelected ? Color.accentColor.opacity(0.08) : Color.clear)
        .accessibilityElement(children: .combine)
        .accessibilityLabel { label in
            label
            ForEach(items) { item in
                Text(item.entry.title)
            }
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("MonthDay.\(day.identifierDate)")
    }
}
