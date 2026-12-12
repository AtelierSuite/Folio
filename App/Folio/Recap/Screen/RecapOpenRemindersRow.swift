import Planner
import SwiftUI

struct RecapOpenRemindersRow: View {
    @Environment(UndoCoordinator.self) private var undoCoordinator
    let recap: RecapDay
    @State private var errorMessage: String?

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
                        do {
                            try await undoCoordinator.moveReminders(movableReminders, toDay: recap.day.end)
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                    }
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("Recap.MoveAllToTomorrow")
            }
        }
        .font(.subheadline)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .alert(
            String(localized: "Reminders.MoveFailed", table: "Recap"),
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )
        ) {} message: {
            Text(errorMessage ?? "")
        }
    }

    private var movableReminders: [ReminderItem] {
        recap.openReminders.filter { !$0.isReadOnly }
    }
}
