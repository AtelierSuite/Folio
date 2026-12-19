import Planner
import SwiftUI

struct EventDetailHeader: View {
    let event: CalendarEvent
    let recurrence: EventRecurrence?
    let eventCalendar: PlannerCalendar?
    var calendar: Calendar = .current

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                if let eventCalendar {
                    Text(eventCalendar.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(event.color.color)
                        .accessibilityLabel(String(localized: "Field.Calendar", table: "EventEditor"))
                        .accessibilityValue(eventCalendar.title)
                }
                Text(event.title.isEmpty ? String(localized: "Detail.Untitled", table: "EventEditor") : event.title)
                    .font(.title.bold())
                    .textSelection(.enabled)
                schedule
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                EventDetailSecondaryTimeZoneLabel(event: event)
                if let recurrence {
                    Label(recurrence.summary, systemImage: "repeat")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .calendarStripe(event.color.color)
            .listRowInsets(EdgeInsets(top: 4, leading: 14, bottom: 4, trailing: 14))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
    }

    private var schedule: some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(dateLines, id: \.self) { line in
                Text(line)
            }
        }
    }

    private var dateLines: [String] {
        let dayStyle = Date.FormatStyle.dateTime.weekday(.wide).month(.wide).day().year()
        if event.isAllDay {
            let lastDay = calendar.date(byAdding: .second, value: -1, to: event.endDate) ?? event.startDate
            if calendar.isDate(event.startDate, inSameDayAs: lastDay) {
                return [event.startDate.formatted(dayStyle), String(localized: "Detail.AllDay", table: "EventEditor")]
            }
            return [
                String(localized: "Detail.From \(event.startDate.formatted(dayStyle))", table: "EventEditor"),
                String(localized: "Detail.To \(lastDay.formatted(dayStyle))", table: "EventEditor")
            ]
        }
        if calendar.isDate(event.startDate, inSameDayAs: event.endDate) {
            return [
                event.startDate.formatted(dayStyle),
                includingDuration((event.startDate..<event.endDate).formatted(.interval.hour().minute()))
            ]
        }
        let dateTimeStyle = Date.FormatStyle.dateTime.month(.abbreviated).day().year().hour().minute()
        let start = String(localized: "Detail.From \(event.startDate.formatted(dateTimeStyle))", table: "EventEditor")
        let end = String(localized: "Detail.To \(event.endDate.formatted(dateTimeStyle))", table: "EventEditor")
        return [start, includingDuration(end)]
    }

    private func includingDuration(_ time: String) -> String {
        let seconds = event.endDate.timeIntervalSince(event.startDate)
        guard seconds > 0 else { return time }
        let units: Set<Duration.UnitsFormatStyle.Unit> = seconds < 60 ? [.seconds] : [.days, .hours, .minutes]
        let duration = Duration.seconds(seconds).formatted(.units(allowed: units, width: .wide))
        return String(localized: "Detail.TimeWithDuration \(time) \(duration)", table: "EventEditor")
    }
}
