import Foundation

public struct MonthDay: Sendable, Hashable, Identifiable {
    public let interval: DateInterval
    public let dayOfMonth: Int
    public let isInMonth: Bool
    public let identifierDate: String

    public init(interval: DateInterval, dayOfMonth: Int, isInMonth: Bool, identifierDate: String = "") {
        self.interval = interval
        self.dayOfMonth = dayOfMonth
        self.isInMonth = isInMonth
        self.identifierDate = identifierDate
    }

    public var id: Date {
        interval.start
    }

    public var date: Date {
        interval.start
    }
}
