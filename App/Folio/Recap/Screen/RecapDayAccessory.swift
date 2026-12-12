import Planner
import SwiftUI

/// Sits above the day's timeline: the daily note and the reminders still open at the end of the day.
struct RecapDayAccessory: View {
    let date: Date
    let recap: RecapDay?
    let onOpenNote: (RecapNoteRoute) -> Void

    var body: some View {
        VStack(spacing: 0) {
            RecapDailyNoteRow(date: date, onOpenNote: onOpenNote)
            if let recap, !recap.openReminders.isEmpty {
                Divider()
                RecapOpenRemindersRow(recap: recap)
            }
            Divider()
        }
    }
}
