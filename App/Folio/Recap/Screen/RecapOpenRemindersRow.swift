import Planner
import SwiftUI

struct RecapOpenRemindersRow: View {
    @Environment(UndoCoordinator.self) private var undoCoordinator
    let recap: RecapDay

    var body: some View {
        HStack {
            Label(
                String(localized: "Reminders.StillOpen \(recap.openReminders.count)", table: "Recap"),
                systemImage: "circle.dashed"
            )
            .foregroundStyle(.secondary)
            Spacer()
            if !movableReminders.isEmpty {
                Button(String(localized: "Reminders.MoveAllToTomorrow", table: "Recap")) {
                    Task {
                        try? await undoCoordinator.moveReminders(movableReminders, toDay: recap.day.end)
                    }
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("Recap.MoveAllToTomorrow")
            }
        }
        .font(.subheadline)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var movableReminders: [ReminderItem] {
        recap.openReminders.filter { !$0.isReadOnly }
    }
}
