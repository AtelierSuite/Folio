import Foundation

extension CalendarStore {
    /// Reminders shown in `interval`, with overdue ones moved to today when `overdueReminderPolicy` says so.
    public func reminders(in interval: DateInterval, calendar: Calendar = .current) async -> [ReminderItem] {
        visibleInterval = interval
        return await backgroundReminders(in: interval, calendar: calendar)
    }

    public func backgroundReminders(in interval: DateInterval, calendar: Calendar = .current) async -> [ReminderItem] {
        let reminders = await repository.reminders(around: interval)
        let schedule = ReminderSchedule(policy: overdueReminderPolicy, calendar: calendar, now: now())
        return await Self.scheduleReminders(visibleReminders(reminders), using: schedule, in: interval)
    }

    public func undatedReminders(calendar: Calendar = .current) async -> [ReminderItem] {
        let startOfToday = calendar.startOfDay(for: now())
        let today = DateInterval(start: startOfToday, duration: 1)
        let reminders = await repository.reminders(around: today)
        return await Self.filterInboxReminders(visibleReminders(reminders), completedSince: startOfToday)
    }

    @concurrent
    private nonisolated static func scheduleReminders(
        _ reminders: [ReminderItem],
        using schedule: ReminderSchedule,
        in interval: DateInterval
    ) async -> [ReminderItem] {
        schedule.reminders(reminders, in: interval)
    }

    @concurrent
    private nonisolated static func filterInboxReminders(
        _ reminders: [ReminderItem],
        completedSince startOfToday: Date
    ) async -> [ReminderItem] {
        ReminderInbox.reminders(from: reminders, completedSince: startOfToday)
    }

    public func setCompleted(_ isCompleted: Bool, for reminder: ReminderItem) async throws {
        try await source.setCompleted(isCompleted, reminderIdentifier: reminder.reference.localIdentifier)
        if isCompleted {
            await reminderNotifications.dismissNotifications(for: reminder.reference)
        }
        await reloadAfterOwnReminderChange()
    }

    public func setOverdueReminderPolicy(_ policy: OverdueReminderPolicy) {
        guard policy != overdueReminderPolicy else { return }
        overdueReminderPolicy = policy
        reminderSettings.overduePolicy = policy
        contentRevision += 1
    }

    public func setGroupsRemindersWithEvents(_ groups: Bool) {
        guard groups != groupsRemindersWithEvents else { return }
        groupsRemindersWithEvents = groups
        reminderSettings.groupsWithEvents = groups
        contentRevision += 1
    }

    private func visibleReminders(_ reminders: [ReminderItem]) -> [ReminderItem] {
        applyingPendingChanges(to: reminders).filter {
            !hiddenCalendarIdentifiers.contains($0.listIdentifier)
                && focusFilter.showsReminder(inList: $0.listIdentifier)
        }
    }
}
