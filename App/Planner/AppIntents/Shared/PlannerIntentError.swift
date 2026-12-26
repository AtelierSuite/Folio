import Foundation

/// The errors App Intents report to Siri and Shortcuts, worded for someone who can't see the app.
public enum PlannerIntentError: Error, Sendable, Equatable, CustomLocalizedStringResourceConvertible {
    case noCalendarAccess
    case noReminderAccess
    case eventNotFound
    case reminderNotFound
    case noteNotFound
    case readOnly
    case noWritableCalendar
    case noWritableReminderList
    case invalidDates
    case emptyTitle
    case notesUnavailable

    public var localizedStringResource: LocalizedStringResource {
        switch self {
        case .noCalendarAccess: IntentStrings.resource("Error.NoCalendarAccess")
        case .noReminderAccess: IntentStrings.resource("Error.NoReminderAccess")
        case .eventNotFound: IntentStrings.resource("Error.EventNotFound")
        case .reminderNotFound: IntentStrings.resource("Error.ReminderNotFound")
        case .noteNotFound: IntentStrings.resource("Error.NoteNotFound")
        case .readOnly: IntentStrings.resource("Error.ReadOnly")
        case .noWritableCalendar: IntentStrings.resource("Error.NoWritableCalendar")
        case .noWritableReminderList: IntentStrings.resource("Error.NoWritableReminderList")
        case .invalidDates: IntentStrings.resource("Error.InvalidDates")
        case .emptyTitle: IntentStrings.resource("Error.EmptyTitle")
        case .notesUnavailable: IntentStrings.resource("Error.NotesUnavailable")
        }
    }

    init(_ error: EventEditingError) {
        switch error {
        case .readOnly: self = .readOnly
        case .noWritableCalendar: self = .noWritableCalendar
        case .invalidDates: self = .invalidDates
        }
    }

    init(_ error: ReminderEditingError) {
        switch error {
        case .invalidDraft: self = .emptyTitle
        case .readOnly: self = .readOnly
        case .listNotFound, .accountNotFound: self = .noWritableReminderList
        }
    }
}

extension PlannerIntentError {
    static func rewording<Value>(
        notFound: PlannerIntentError,
        _ operation: () async throws -> Value
    ) async throws -> Value {
        do {
            return try await operation()
        } catch let error as EventEditingError {
            throw PlannerIntentError(error)
        } catch let error as ReminderEditingError {
            throw PlannerIntentError(error)
        } catch CalendarDataSourceError.itemNotFound {
            throw notFound
        }
    }
}
