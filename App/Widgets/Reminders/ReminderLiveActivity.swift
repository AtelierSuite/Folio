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
                    ReminderActivityRows(group: group, isDynamicIsland: true)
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
    var isDynamicIsland = false

    var body: some View {
        let entries = group.entries
        let compactRows = isDynamicIsland && entries.count == 3
        VStack(spacing: compactRows ? 0 : 8) {
            ForEach(entries) { entry in
                HStack(spacing: 10) {
                    Button(intent: CompleteActivityReminderIntent(identifier: entry.id)) {
                        Image(systemName: "circle")
                            .font(.title2)
                            .frame(width: 32, height: compactRows ? 34 : 36)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(entry.isReadOnly)
                    .accessibilityLabel(String(localized: "Reminder.MarkCompleted", table: "Widgets"))
                    .accessibilityValue(Text(verbatim: entry.title))
                    Text(verbatim: entry.title)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(entries.count == 1 ? 2 : 1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if group.overflow > 0, entry.id == entries.last?.id {
                        Text(verbatim: "+\(group.overflow)")
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .fixedSize()
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(.primary.opacity(0.14), in: Capsule())
                            .padding(.trailing, isDynamicIsland ? 10 : 0)
                    }
                    if group.canSnooze(entry) {
                        ReminderActivitySnoozeButton(entry: entry, minutes: group.snoozeMinutes)
                    }
                }
            }
        }
        .dynamicTypeSize(...(entries.count == 3 ? DynamicTypeSize.xLarge : .xxLarge))
    }
}
#endif
