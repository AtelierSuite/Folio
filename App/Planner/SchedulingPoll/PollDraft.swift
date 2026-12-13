import Foundation

public struct PollOptionDraft: Identifiable, Hashable, Sendable {
    public let id: UUID
    public var startDate: Date

    public init(id: UUID = UUID(), startDate: Date) {
        self.id = id
        self.startDate = startDate
    }
}

public struct PollDraft: Hashable, Sendable {
    public var isPolling = false
    public var options: [PollOptionDraft] = []
    public var duration: TimeInterval = 3_600
    public var expiryDays = 7

    public static let durations: [TimeInterval] = [1_800, 3_600, 5_400, 7_200, 10_800, 14_400]
    public static let expiryDayOptions: [Int] = [1, 7, 14, 30]

    public init(
        isPolling: Bool = false,
        options: [PollOptionDraft] = [],
        duration: TimeInterval = 3_600,
        expiryDays: Int = 7
    ) {
        self.isPolling = isPolling
        self.options = options
        self.duration = duration
        self.expiryDays = expiryDays
    }

    public var startDates: [Date] {
        get { options.map(\.startDate) }
        set { options = newValue.map { PollOptionDraft(startDate: $0) } }
    }

    public var distinctStartDates: [Date] {
        var seenMinutes: Set<Int> = []
        var unique: [Date] = []
        for date in options.map(\.startDate).sorted() {
            let minuteBucket = Int(floor(date.timeIntervalSince1970 / 60))
            if seenMinutes.insert(minuteBucket).inserted {
                unique.append(date)
            }
        }
        return unique
    }

    public var hasDuplicateOptionTimes: Bool {
        distinctStartDates.count < options.count
    }

    public var canSave: Bool {
        isPolling ? distinctStartDates.count >= 2 && !hasDuplicateOptionTimes : true
    }

    public mutating func addOption(after date: Date, calendar: Calendar = .current) {
        let base = options.last?.startDate ?? date
        let nextDate = calendar.date(byAdding: .day, value: 1, to: base) ?? base
        options.append(PollOptionDraft(startDate: nextDate))
    }
}
