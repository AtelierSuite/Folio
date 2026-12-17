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
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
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
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(entry.isReadOnly)
                    .accessibilityLabel(String(localized: "Reminder.MarkCompleted", table: "Widgets"))
                    .accessibilityValue(Text(verbatim: entry.title))
                    Text(verbatim: entry.title)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(entry.due, style: .time)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .layoutPriority(1)
                }
            }
            if group.overflow > 0 {
                Text(verbatim: "+\(group.overflow)")
                    .font(.caption)
                    .lineLimit(1)
                    .foregroundStyle(.secondary)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}
#endif
