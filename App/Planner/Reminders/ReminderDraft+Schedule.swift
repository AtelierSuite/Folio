import Foundation

extension ReminderDraft {
    public mutating func setHasDueDate(_ hasDueDate: Bool, defaultDate: Date, calendar: Calendar = .current) {
        if hasDueDate {
            dueDate = dueDate ?? calendar.startOfDay(for: defaultDate)
        } else {
            dueDate = nil
            hasDueTime = false
            recurrence = nil
        }
    }

    public mutating func setHasDueTime(_ hasTime: Bool, now: Date = .now, calendar: Calendar = .current) {
        let day = calendar.startOfDay(for: dueDate ?? now)
        if hasTime {
            let nextHour = calendar.component(.hour, from: now) + 1
            let rollsOver = nextHour == 24 && calendar.isDate(day, inSameDayAs: now)
            let dueDay = rollsOver ? calendar.date(byAdding: .day, value: 1, to: day) ?? day : day
            dueDate = calendar.date(bySettingHour: nextHour % 24, minute: 0, second: 0, of: dueDay) ?? dueDay
        } else {
            dueDate = day
            alarms.removeAll(where: \.isRelative)
        }
        hasDueTime = hasTime
    }
}
