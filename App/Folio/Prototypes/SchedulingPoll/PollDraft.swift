import Foundation

struct PollOptionDraft: Identifiable, Hashable {
    let id: UUID
    var startDate: Date

    init(id: UUID = UUID(), startDate: Date) {
        self.id = id
        self.startDate = startDate
    }
}

struct PollDraft: Hashable {
    var isPolling = false
    var options: [PollOptionDraft] = []
    var duration: TimeInterval = 3600

    static let durations: [TimeInterval] = [1800, 3600, 5400, 7200, 10800, 14400]

    var startDates: [Date] {
        get { options.map(\.startDate) }
        set { options = newValue.map { PollOptionDraft(startDate: $0) } }
    }

    var canSave: Bool {
        isPolling ? options.count >= 2 : true
    }

    mutating func addOption(after date: Date, calendar: Calendar = .current) {
        let base = options.last?.startDate ?? date
        let nextDate = calendar.date(byAdding: .day, value: 1, to: base) ?? base
        options.append(PollOptionDraft(startDate: nextDate))
    }
}
