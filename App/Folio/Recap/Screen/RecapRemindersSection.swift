import Planner
import SwiftUI

struct RecapRemindersSection: View {
    @Environment(UndoCoordinator.self) private var undoCoordinator
    let recap: RecapDay
    let onEdit: (ReminderItem) -> Void

    var body: some View {
        Section {
            if recap.reminderCount == 0 {
                Text(String(localized: "Reminders.Empty", table: "Recap"))
                    .foregroundStyle(.secondary)
            }
            ForEach(recap.openReminders) { reminder in
                AgendaReminderRow(reminder: reminder, showsDueDay: isOverdue(reminder)) {
                    onEdit(reminder)
                }
                .swipeActions(edge: .trailing) {
                    if !reminder.isReadOnly {
                        Button(
                            String(localized: "Reminders.Tomorrow", table: "Recap"),
                            systemImage: "arrow.turn.down.right"
                        ) {
                            move([reminder])
                        }
                        .tint(.orange)
                    }
                }
                .contextMenu {
                    if !reminder.isReadOnly {
                        Button(
                            String(localized: "Reminders.MoveToTomorrow", table: "Recap"),
                            systemImage: "arrow.turn.down.right"
                        ) {
                            move([reminder])
                        }
                    }
                }
            }
            ForEach(recap.completedReminders) { reminder in
                AgendaReminderRow(reminder: reminder) {
                    onEdit(reminder)
                }
            }
            if movableReminders.count > 1 {
                Button(
                    String(localized: "Reminders.MoveAllToTomorrow", table: "Recap"),
                    systemImage: "arrow.turn.down.right"
                ) {
                    move(movableReminders)
                }
                .accessibilityIdentifier("Recap.MoveAllToTomorrow")
            }
        } header: {
            Text(String(localized: "Section.Reminders", table: "Recap"))
        }
    }

    private var movableReminders: [ReminderItem] {
        recap.openReminders.filter { !$0.isReadOnly }
    }

    private func isOverdue(_ reminder: ReminderItem) -> Bool {
        reminder.dueDate.map { $0 < recap.day.start } ?? false
    }

    private func move(_ reminders: [ReminderItem]) {
        Task {
            try? await undoCoordinator.moveReminders(reminders, toDay: recap.day.end)
        }
    }
}
