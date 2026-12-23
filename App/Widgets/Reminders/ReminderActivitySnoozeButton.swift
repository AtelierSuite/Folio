#if os(iOS)
import AppIntents
import Planner
import SwiftUI

struct ReminderActivitySnoozeButton: View {
    let entry: ReminderActivityPlan.Entry
    let minutes: Int

    var body: some View {
        Button(intent: SnoozeActivityReminderIntent(entry: entry, minutes: minutes)) {
            HStack(spacing: 4) {
                Image(systemName: "zzz")
                Text(verbatim: NotificationSnoozeDurations.compactTitle(forMinutes: minutes))
                    .monospacedDigit()
            }
            .font(.caption.weight(.semibold))
            .fixedSize()
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(.primary.opacity(0.14), in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(NotificationAction.snoozeShort.title(
            snoozing: NotificationSnoozeDurations(shortMinutes: minutes, longMinutes: minutes)
        ))
        .accessibilityValue(Text(verbatim: entry.title))
    }
}
#endif
