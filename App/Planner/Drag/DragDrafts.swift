import Foundation

extension EventDraft {
    public func moved(to interval: DateInterval) -> EventDraft {
        var draft = self
        draft.startDate = interval.start
        draft.endDate = interval.end
        return draft
    }
}

extension ReminderDraft {
    public func rescheduled(to dueDate: Date, hasDueTime: Bool) -> ReminderDraft {
        var draft = self
        draft.dueDate = dueDate
        draft.hasDueTime = hasDueTime
        return draft
    }
}

extension ReminderDraft {
    /// Moves the reminder to `day`, keeping its time of day when it has one.
    public func moved(toDay day: Date, calendar: Calendar = .current) -> ReminderDraft {
        let start = calendar.startOfDay(for: day)
        guard hasDueTime, let dueDate else { return rescheduled(to: start, hasDueTime: false) }
        let time = calendar.dateComponents([.hour, .minute], from: dueDate)
        let moved = calendar.date(bySettingHour: time.hour ?? 0, minute: time.minute ?? 0, second: 0, of: start)
        return rescheduled(to: moved ?? start, hasDueTime: true)
    }
}
