#if DEBUG
import Foundation
import Planner

enum WatchScreenshotEvents {
    static var isEnabled: Bool {
        ProcessInfo.processInfo.arguments.contains(ScreenshotSamples.launchArgument)
    }

    static func events(
        in interval: DateInterval, anchor: Date = .now, calendar: Calendar = .current
    ) -> [CalendarEvent] {
        let samples = ScreenshotSamples.current
        let colors = Dictionary(
            samples.calendars.map { ($0.key, color(fromHex: $0.colorHex)) }, uniquingKeysWith: { first, _ in first }
        )
        let monday = ScreenshotSamples.monday(ofWeekContaining: anchor, calendar: calendar)
        let events = [0, 7].flatMap { weekOffset in
            samples.events.compactMap { sample -> CalendarEvent? in
                let slot = slot(for: sample)
                guard let day = calendar.date(byAdding: .day, value: sample.day + weekOffset, to: monday),
                      let start = calendar.date(
                          bySettingHour: slot.hour, minute: slot.minute, second: 0, of: day
                      )
                else { return nil }
                return WatchSampleEvents.event(
                    slot.title,
                    location: sample.location,
                    start: start,
                    hours: sample.isAllDay ? 24 : slot.hours,
                    color: colors[sample.calendar] ?? .gray,
                    isAllDay: sample.isAllDay
                )
            }
        }
        return events.filter { $0.overlaps(interval) }.sorted { $0.startDate < $1.startDate }
    }

    private struct Slot {
        let title: String
        let hour: Int
        let minute: Int
        let hours: Double
    }

    private static func slot(for sample: ScreenshotSamples.SampleEvent) -> Slot {
        #if ATELIER_SCREENSHOTS
        let japanese = Locale.preferredLanguages.first?.hasPrefix("ja") == true
        switch (sample.day, sample.hour) {
        case (0, 8):
            return Slot(title: japanese ? "アロナと朝会" : "Homeroom", hour: 9, minute: 20, hours: 0.5)
        case (0, 10):
            return Slot(title: japanese ? "勉強会" : "Study hall", hour: 10, minute: 0, hours: 0.75)
        case (0, 13):
            return Slot(title: sample.title, hour: 13, minute: 30, hours: sample.hours)
        case (1, 9):
            return Slot(title: japanese ? "弓道の練習" : "Archery", hour: 9, minute: 45, hours: 0.75)
        case (1, 11):
            return Slot(title: sample.title, hour: 12, minute: 0, hours: sample.hours)
        default: break
        }
        #endif
        return Slot(title: sample.title, hour: sample.hour, minute: sample.minute, hours: sample.hours)
    }

    private static func color(fromHex hex: UInt32) -> PlannerColor {
        PlannerColor(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
#endif
