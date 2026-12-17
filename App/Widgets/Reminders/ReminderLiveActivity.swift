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
                .padding(.vertical, 12)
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
        VStack(spacing: 8) {
            ForEach(group.entries) { entry in
                HStack(spacing: 10) {
                    Button(intent: CompleteActivityReminderIntent(identifier: entry.id)) {
                        Image(systemName: "circle")
                            .font(.title2)
                            .frame(width: 32, height: 36)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(entry.isReadOnly)
                    .accessibilityLabel(String(localized: "Reminder.MarkCompleted", table: "Widgets"))
                    .accessibilityValue(Text(verbatim: entry.title))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: entry.title)
                            .font(.subheadline.weight(.medium))
                            .lineLimit(group.entries.count == 1 ? 2 : 1)
                            .truncationMode(.tail)
                        HStack {
                            Text(entry.due, style: .time)
                            if group.overflow > 0, entry.id == group.entries.last?.id {
                                Spacer()
                                Text(verbatim: "+\(group.overflow)")
                                    .fontWeight(.semibold)
                            }
                        }
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .dynamicTypeSize(...(group.entries.count == 3 ? DynamicTypeSize.xLarge : .xxLarge))
    }
}
#endif
