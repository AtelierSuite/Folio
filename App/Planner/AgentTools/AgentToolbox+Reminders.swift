import Foundation

extension AgentToolbox {
    private var reminderActions: ReminderIntentActions {
        ReminderIntentActions(store: calendarStore, calendar: calendar)
    }

    private var reminderLookup: ReminderLookup {
        ReminderLookup(source: calendarStore.source, visibilityStorage: visibilityStorage)
    }

    func listReminders(_ arguments: AgentToolArguments) async throws -> AgentListResult<AgentReminderResult> {
        try await prepareForReminders()
        let listIdentifier = try checkedCalendar(arguments.string("list_id"), among: calendarStore.reminderLists)
        let dueBy = try arguments.date("due_by", calendar: calendar)
        let includesCompleted = arguments.boolean("include_completed") ?? false
        let reminders = await reminderLookup.visibleReminders(now: now())
            .filter { includesCompleted || !$0.isCompleted }
            .filter { listIdentifier == nil || $0.listIdentifier == listIdentifier }
            .filter { reminder in
                guard let dueBy else { return true }
                guard let dueDate = reminder.dueDate else { return false }
                return dueBy.hasTime ? dueDate <= dueBy.date : dueDate < dueBy.inclusiveEnd(calendar: calendar)
            }
            .filter { Self.matches(arguments.string("query"), in: [$0.title, $0.notes]) }
        return AgentListResult(reminders, limit: arguments.integer("limit"), result)
    }

    func createReminder(_ arguments: AgentToolArguments) async throws -> AgentReminderResult {
        try await prepareForReminders()
        let due = try arguments.date("due", calendar: calendar)
        let request = NewReminderRequest(
            title: try arguments.requiredString("title"),
            dueDate: due?.date,
            listIdentifier: try checkedCalendar(arguments.string("list_id"), among: calendarStore.reminderLists),
            notes: arguments.string("notes"),
            alertAtDueTime: due?.hasTime ?? false
        )
        return result(for: try await reminderActions.createReminder(request))
    }

    func updateReminder(_ arguments: AgentToolArguments) async throws -> AgentReminderResult {
        let reminder = try await reminder(arguments)
        let due = try arguments.date("due", calendar: calendar)
        let changes = ReminderChanges(
            title: arguments.string("title"),
            dueDate: due?.date,
            hasDueTime: due?.hasTime,
            listIdentifier: try checkedCalendar(arguments.string("list_id"), among: calendarStore.reminderLists),
            notes: arguments.string("notes")
        )
        return result(for: try await reminderActions.editReminder(ReminderEntity(reminder), with: changes))
    }

    func completeReminder(_ arguments: AgentToolArguments) async throws -> AgentReminderResult {
        let entity = ReminderEntity(try await reminder(arguments))
        _ = try await reminderActions.setCompleted(arguments.boolean("completed") ?? true, for: entity)
        return result(for: try await reminderActions.reminder(for: entity))
    }

    func deleteReminder(_ arguments: AgentToolArguments) async throws -> AgentDeletionResult {
        let reminder = try await reminder(arguments)
        try await reminderActions.deleteReminder(ReminderEntity(reminder))
        return AgentDeletionResult(deleted: reminder.title)
    }

    private func reminder(_ arguments: AgentToolArguments) async throws -> ReminderItem {
        try await prepareForReminders()
        let identifier = try arguments.requiredString("reminder_id")
        guard let reminder = await reminderLookup.reminders(withIdentifiers: [identifier], now: now()).first else {
            throw PlannerIntentError.reminderNotFound
        }
        return reminder
    }

    private func prepareForReminders() async throws {
        guard calendarStore.reminderAuthorization.allowsReading else { throw PlannerIntentError.noReminderAccess }
        await calendarStore.loadCalendarsIfNeeded()
    }

    private func result(for reminder: ReminderItem) -> AgentReminderResult {
        AgentReminderResult(reminder, listTitle: title(ofCalendar: reminder.listIdentifier), calendar: calendar)
    }
}
