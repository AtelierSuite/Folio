#if os(iOS)
import ActivityKit
import AppIntents
import Planner
import SwiftUI
import WidgetKit

struct ReminderLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ReminderActivityAttributes.self) { context in
            ReminderActivityRows(group: context.state)
                .padding()
                .activityBackgroundTint(.clear)
                .widgetURL(CalendarDeepLink.url(forDay: context.state.start))
        } dynamicIsland: { context in
            let group = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    ReminderActivityRows(group: group)
                }
            } compactLeading: {
                Image(systemName: "checklist")
            } compactTrailing: {
                Text(verbatim: String(group.entries.count + group.overflow))
            } minimal: {
                Image(systemName: "checklist")
            }
            .widgetURL(CalendarDeepLink.url(forDay: group.start))
        }
    }
}

private struct ReminderActivityRows: View {
    let group: ReminderActivityPlan.Group

    var body: some View {
        VStack(spacing: 4) {
            ForEach(group.entries) { entry in
                HStack(spacing: 8) {
                    Button(intent: CompleteActivityReminderIntent(identifier: entry.id)) {
                        Image(systemName: "circle")
                            .font(.title2)
                            .frame(width: 32, height: 32)
                    }
                    .buttonStyle(.plain)
                    .disabled(entry.isReadOnly)
                    .accessibilityLabel(String(localized: "Reminder.MarkCompleted", table: "Widgets"))
                    .accessibilityValue(Text(verbatim: entry.title))
                    Text(verbatim: entry.title)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Text(entry.due, style: .time)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .fixedSize()
                }
            }
            if group.overflow > 0 {
                Text(verbatim: "+\(group.overflow)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
#endif
