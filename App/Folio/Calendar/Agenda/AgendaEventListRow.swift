import Planner
import SwiftUI

struct AgendaEventListRow: View {
    @Environment(\.eventActions) private var actions
    let group: EventDuplicateGroup
    let showsDivider: Bool
    let reminders: [ReminderItem]
    let onOpenReminder: (ReminderItem) -> Void

    private var event: CalendarEvent {
        group.primary
    }

    private var isPending: Bool {
        event.invitationCardStyle == .outlined
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header.padding(.vertical, 10)
            ForEach(reminders) { reminder in
                AgendaReminderRow(reminder: reminder, eventStart: event.startDate) { onOpenReminder(reminder) }
                    .padding(.vertical, 10)
                    .frame(minHeight: 44)
            }
        }
        .calendarStripe(event.color.color.opacity(isPending ? 0.35 : 1), verticalInset: 8)
        .padding(.horizontal, 16)
        .overlay(alignment: .bottom) {
            if showsDivider {
                AgendaRowDivider(leadingInset: 32)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            AgendaEventRow(event: event, duplicateCount: group.count)
                .accessibilityElement(children: .combine)
                .eventInteractions(event, actions: actions)
            if let meetingLink = event.meetingLink {
                JoinMeetingButton(link: meetingLink, style: .capsule)
            }
        }
        .invitationStatusStyle(event.invitationCardStyle)
    }
}
