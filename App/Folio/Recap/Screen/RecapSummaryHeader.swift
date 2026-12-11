import Planner
import SwiftUI

struct RecapSummaryHeader: View {
    let recap: RecapDay

    var body: some View {
        Section {
            HStack(spacing: 16) {
                RecapProgressRing(done: recap.completedReminders.count, total: recap.reminderCount)
                VStack(alignment: .leading, spacing: 4) {
                    Text(recap.day.start, format: .dateTime.weekday(.wide).month(.wide).day())
                        .font(.headline)
                    Text(reminderSummary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(String(localized: "Summary.Events \(recap.events.count)", table: "Recap"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
        }
    }

    private var reminderSummary: String {
        guard recap.reminderCount > 0 else {
            return String(localized: "Summary.NoReminders", table: "Recap")
        }
        return String(
            localized: "Summary.RemindersDone \(recap.completedReminders.count) \(recap.reminderCount)", table: "Recap"
        )
    }
}

struct RecapProgressRing: View {
    let done: Int
    let total: Int

    private var progress: Double {
        total == 0 ? 1 : Double(done) / Double(total)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(.quaternary, lineWidth: 6)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: progress >= 1 ? "checkmark" : "checklist")
                .font(.title3.weight(.semibold))
                .foregroundStyle(progress >= 1 ? Color.accentColor : .secondary)
        }
        .frame(width: 52, height: 52)
        .animation(.snappy, value: progress)
        .accessibilityHidden(true)
    }
}
