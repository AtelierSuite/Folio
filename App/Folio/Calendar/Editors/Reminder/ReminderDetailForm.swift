import Planner
import SwiftUI

struct ReminderDetailForm: View {
    @Environment(CalendarStore.self) private var store
    @ScaledMetric(relativeTo: .title) private var halfTitleCapHeight: CGFloat = 10
    let reminder: ReminderItem
    let draft: ReminderDraft
    let earlyAlerts: [ReminderEarlyAlert]
    let onToggleCompletion: () -> Void

    var body: some View {
        Form {
            header
            if reminder.isReadOnly {
                Label(String(localized: "ReadOnly.Notice", table: "ReminderEditor"), systemImage: "lock.fill")
                    .foregroundStyle(.secondary)
            }
            if !draft.notes.isEmpty {
                Section(String(localized: "Field.Notes", table: "ReminderEditor")) {
                    Text(draft.notes).textSelection(.enabled)
                }
            }
            if draft.url != nil || draft.recurrence != nil {
                Section {
                    if let url = draft.url {
                        Link(url.absoluteString, destination: url)
                    }
                    if let recurrence = draft.recurrence {
                        let frequency = recurrence.frequency
                        let label = recurrence.interval == 1
                            ? frequency.title : frequency.intervalTitle(recurrence.interval)
                        LabeledContent(String(localized: "Field.Repeat", table: "ReminderEditor"), value: label)
                    }
                }
            }
            let alerts = draft.alarms.map(\.title) + earlyAlerts.map(\.title)
            if !alerts.isEmpty {
                Section(String(localized: "Alerts.Header", table: "ReminderEditor")) {
                    ForEach(alerts.indices, id: \.self) { index in
                        Text(alerts[index])
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var header: some View {
        CalendarDetailHeader(color: reminder.color.color) {
            HStack {
                if let list = store.reminderLists.first(where: { $0.id == draft.listIdentifier }) {
                    Text(list.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(reminder.color.color)
                        .accessibilityLabel(String(localized: "Field.List", table: "ReminderEditor"))
                        .accessibilityValue(list.title)
                }
                if draft.priority != .none {
                    Spacer(minLength: 4)
                    ReminderPriorityIcon(priority: draft.priority)
                        .font(.subheadline)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Button(action: onToggleCompletion) {
                    Image(systemName: reminder.isCompleted ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundStyle(reminder.color.color)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, -10)
                .padding(.vertical, -6)
                .alignmentGuide(.firstTextBaseline) { dimensions in
                    dimensions[VerticalAlignment.center] + halfTitleCapHeight
                }
                .disabled(reminder.isReadOnly)
                .accessibilityLabel(String(
                    localized: reminder.isCompleted ? "Reminder.MarkIncomplete" : "Reminder.MarkCompleted",
                    table: "Agenda"
                ))
                Text(draft.title)
                    .font(.title.bold())
                    .strikethrough(reminder.isCompleted)
                    .textSelection(.enabled)
            }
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
