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
                    ReminderActivityRows(group: group, rowLimit: 2)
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
    var rowLimit = 3

    var body: some View {
        let entries = group.entries.prefix(rowLimit)
        let overflow = group.overflow + group.entries.count - entries.count
        VStack(spacing: 8) {
            ForEach(entries) { entry in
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
                            .lineLimit(entries.count == 1 ? 2 : 1)
                            .truncationMode(.tail)
                        HStack {
                            Text(entry.due, style: .time)
                            if overflow > 0, entry.id == entries.last?.id {
                                Spacer()
                                Text(verbatim: "+\(overflow)")
                                    .fontWeight(.semibold)
                                    .padding(.trailing, rowLimit == 2 ? 16 : 0)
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
        .dynamicTypeSize(...(entries.count == 3 ? DynamicTypeSize.xLarge : .xxLarge))
    }
}
#endif
