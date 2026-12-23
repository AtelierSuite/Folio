import Foundation

public struct ReminderActivityPlan: Sendable {
    public static let limit = 4
    private static let window: TimeInterval = 15 * 60

    public struct Entry: Codable, Hashable, Identifiable, Sendable {
        public let id: String
        public let title: String
        public let due: Date
        public let isReadOnly: Bool

        static func displayTitle(_ title: String) -> String {
            let line = title.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            // ActivityKit limits payload bytes, and a single emoji can contain many scalars.
            guard line.utf8.count > 360 else { return line }
            var prefix = ""
            for character in line {
                guard prefix.utf8.count + character.utf8.count <= 357 else { break }
                prefix.append(character)
            }
            return prefix + "…"
        }
    }

    public struct Group: Codable, Hashable, Sendable {
        public let start: Date
        public var entries: [Entry]
        public let overflow: Int

        /// The reminders due as the activity starts. Later ones in the group still need their own alert.
        public var alertedDueDates: [String: Date] {
            Dictionary(entries.filter { $0.due == start }.map { ($0.id, $0.due) }) { first, _ in first }
        }

        init(start: Date, members: [Entry]) {
            self.start = start
            entries = Array(members.prefix(3))
            overflow = members.count - entries.count
        }
    }

    public let groups: [Group]

    public init(reminders: [ReminderItem], now: Date, activeStarts: [Date]) {
        let entries = reminders.compactMap { reminder -> Entry? in
            guard !reminder.isCompleted, reminder.hasDueTime, let due = reminder.dueDate,
                  reminder.alarms.contains(where: { $0.fireDate(dueDate: due) == due }) else { return nil }
            return Entry(
                id: reminder.id, title: Entry.displayTitle(reminder.title), due: due, isReadOnly: reminder.isReadOnly
            )
        }.sorted { ($0.due, $0.id) < ($1.due, $1.id) }

        var planned: [Group] = []
        var remaining = entries[...]
        // Preserve the original window when the first reminder in a running group is completed.
        for start in activeStarts.sorted() where start <= now {
            remaining = remaining.drop { $0.due < start }
            let members = remaining.prefix { $0.due.timeIntervalSince(start) <= Self.window }
            if !members.isEmpty {
                planned.append(Group(start: start, members: Array(members)))
                remaining = remaining.dropFirst(members.count)
            }
        }
        remaining = remaining.drop { $0.due <= now }
        while let first = remaining.first, planned.count < Self.limit {
            let members = remaining.prefix { $0.due.timeIntervalSince(first.due) <= Self.window }
            planned.append(Group(start: first.due, members: Array(members)))
            remaining = remaining.dropFirst(members.count)
        }
        groups = planned
    }
}
