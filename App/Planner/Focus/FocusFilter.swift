import Foundation

/// What Folio shows while a Focus with a Folio filter is on. `nil` identifiers mean every calendar or list.
public struct FocusFilter: Codable, Hashable, Sendable {
    public var calendarIdentifiers: Set<String>?
    public var reminderListIdentifiers: Set<String>?
    public var showsEvents: Bool
    public var showsReminders: Bool
    public var showsSleep: Bool
    public var showsWorkouts: Bool
    public var showsMedications: Bool

    public static let unfiltered = FocusFilter()

    public init(
        calendarIdentifiers: Set<String>? = nil,
        reminderListIdentifiers: Set<String>? = nil,
        showsEvents: Bool = true,
        showsReminders: Bool = true,
        showsSleep: Bool = true,
        showsWorkouts: Bool = true,
        showsMedications: Bool = true
    ) {
        self.calendarIdentifiers = calendarIdentifiers.flatMap { $0.isEmpty ? nil : $0 }
        self.reminderListIdentifiers = reminderListIdentifiers.flatMap { $0.isEmpty ? nil : $0 }
        self.showsEvents = showsEvents
        self.showsReminders = showsReminders
        self.showsSleep = showsSleep
        self.showsWorkouts = showsWorkouts
        self.showsMedications = showsMedications
    }

    public var isUnfiltered: Bool {
        self == .unfiltered
    }

    public func showsEvent(inCalendar calendarIdentifier: String) -> Bool {
        showsEvents && (calendarIdentifiers?.contains(calendarIdentifier) ?? true)
    }

    public func showsReminder(inList listIdentifier: String) -> Bool {
        showsReminders && (reminderListIdentifiers?.contains(listIdentifier) ?? true)
    }
}
