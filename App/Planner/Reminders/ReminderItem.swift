import Foundation

public struct ReminderItem: Identifiable, Sendable, Hashable {
    public let reference: CalendarItemReference
    public let listIdentifier: String
    public let title: String
    public let notes: String?
    public let dueDate: Date?
    public let hasDueTime: Bool
    public let isCompleted: Bool
    public let completionDate: Date?
    public let priority: Int
    public let color: PlannerColor
    public let isRecurring: Bool
    public let isReadOnly: Bool
    public let url: URL?
    public let alarms: [ReminderAlarm]
    public let recurrence: ReminderRecurrence?
    public let origin: CalendarOrigin?
    /// Set on overdue reminders shown on a later day instead of their due date.
    public internal(set) var carriedForwardDate: Date?

    public init(
        reference: CalendarItemReference,
        listIdentifier: String,
        title: String,
        notes: String? = nil,
        dueDate: Date? = nil,
        hasDueTime: Bool = false,
        isCompleted: Bool = false,
        completionDate: Date? = nil,
        priority: Int = 0,
        color: PlannerColor = .gray,
        isRecurring: Bool = false,
        isReadOnly: Bool = false,
        url: URL? = nil,
        alarms: [ReminderAlarm] = [],
        recurrence: ReminderRecurrence? = nil,
        origin: CalendarOrigin? = nil
    ) {
        self.reference = reference
        self.listIdentifier = listIdentifier
        self.title = title
        self.notes = notes
        self.dueDate = dueDate
        self.hasDueTime = hasDueTime
        self.isCompleted = isCompleted
        self.completionDate = completionDate
        self.priority = priority
        self.color = color
        self.isRecurring = isRecurring
        self.isReadOnly = isReadOnly
        self.url = url
        self.alarms = alarms
        self.recurrence = recurrence
        self.origin = origin
    }

    public var id: String {
        reference.localIdentifier
    }

    public var scheduledDate: Date? {
        carriedForwardDate ?? dueDate
    }

    public var isCarriedForward: Bool {
        carriedForwardDate != nil
    }

    public func isDue(in interval: DateInterval) -> Bool {
        guard let scheduledDate else { return false }
        return interval.start <= scheduledDate && scheduledDate < interval.end
    }

    public func isDue(before date: Date) -> Bool {
        guard let scheduledDate else { return false }
        return scheduledDate < date
    }
}
