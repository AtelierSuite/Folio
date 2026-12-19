import Planner
import SwiftUI

struct ReminderEditorHeader: View {
    @Binding var draft: ReminderDraft
    let lists: [PlannerCalendar]
    let isReadOnly: Bool

    var body: some View {
        let list = lists.first { $0.id == draft.listIdentifier }
        let color = list?.color.color ?? .secondary
        let name = list?.title ?? String(localized: "List.None", table: "ReminderEditor")
        CalendarDetailHeader(color: color) {
            Group {
                if isReadOnly {
                    Text(name)
                } else {
                    Menu {
                        ReminderListPicker(draft: $draft, lists: lists)
                            .pickerStyle(.inline)
                    } label: {
                        HStack(spacing: 4) {
                            Text(name)
                            Image(systemName: "chevron.down").font(.caption2.bold())
                        }
                    }
                    .buttonStyle(.borderless)
                    .menuIndicator(.hidden)
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(color)
            .accessibilityLabel(String(localized: "Field.List", table: "ReminderEditor"))
            .accessibilityValue(name)
            TextField(String(localized: "Field.Title", table: "ReminderEditor"), text: $draft.title, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.title.bold())
                .disabled(isReadOnly)
            if let dueDate = draft.dueDate {
                VStack(alignment: .leading, spacing: 3) {
                    Text(dueDate, format: .dateTime.weekday(.wide).month(.wide).day().year())
                    if draft.hasDueTime {
                        Text(dueDate, style: .time)
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
        }
    }
}
