import Planner
import SwiftUI

struct AgendaDaySection: View {
    let day: AgendaDay
    let onOpenReminder: (ReminderItem) -> Void

    var body: some View {
        let associations = AssociatedReminders(groups: day.eventGroups, reminders: day.reminders)
        Section {
            ForEach(day.eventGroups) { group in
                AgendaEventListRow(
                    group: group, showsDivider: group.id != day.eventGroups.last?.id,
                    reminders: associations.byEvent[group.id] ?? [], onOpenReminder: onOpenReminder
                )
                .agendaListRow()
            }
            if !associations.standalone.isEmpty {
                AgendaReminderGroup(reminders: associations.standalone, onOpen: onOpenReminder)
                    .agendaListRow()
            }
        } header: {
            AgendaDaySectionHeader(date: day.interval.start)
                .agendaListRow()
        }
    }
}
