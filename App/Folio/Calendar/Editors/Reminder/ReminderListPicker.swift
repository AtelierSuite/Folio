import Planner
import SwiftUI

struct ReminderListPicker: View {
    @Binding var draft: ReminderDraft
    let lists: [PlannerCalendar]

    var body: some View {
        Picker(String(localized: "Field.List", table: "ReminderEditor"), selection: $draft.listIdentifier) {
            if draft.listIdentifier.isEmpty {
                Text(String(localized: "List.None", table: "ReminderEditor")).tag("")
            }
            ForEach(CalendarAccountGroup.groups(from: lists)) { group in
                Section(group.title) {
                    ForEach(group.calendars) { list in
                        Label {
                            Text(list.title)
                        } icon: {
                            Image(calendarDot: list.color)
                        }
                        .tag(list.id)
                    }
                }
            }
        }
    }
}
