import Foundation

struct PollDraft: Hashable {
    var isPolling = false
    var startDates: [Date] = []
    var duration: TimeInterval = 3600

    static let durations: [TimeInterval] = [1800, 3600, 5400, 7200, 10800, 14400]

    var canSave: Bool {
        isPolling ? startDates.count >= 2 : true
    }

    mutating func addOption(after date: Date, calendar: Calendar = .current) {
        let base = startDates.last ?? date
        startDates.append(calendar.date(byAdding: .day, value: 1, to: base) ?? base)
    }
}
