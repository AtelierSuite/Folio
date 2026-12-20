import Planner
import SwiftUI

struct RecapOpenRemindersRow: View {
    @Environment(UndoCoordinator.self) private var undoCoordinator
    let summary: RecapSummary
    @Binding var errorMessage: String?
    @State private var planning = false
    @State private var saving = false

    private var movable: [ReminderItem] {
        summary.recap.openReminders.filter { !$0.isReadOnly }
    }

    private var tomorrow: Date { summary.recap.day.end }

    var body: some View {
        Group {
            if !summary.recap.openReminders.isEmpty {
                Section(String(localized: "Summary.Open", table: "Recap")) {
                    ForEach(summary.recap.openReminders) { reminder in
                        row(reminder)
                    }
                    if movable.count > 1 {
                        Button(String(localized: "Reminders.MoveAllToTomorrow", table: "Recap")) {
                            move(movable)
                        }
                        .accessibilityIdentifier("Recap.MoveAllToTomorrow")
                    }
                }
            }
            if !summary.tomorrow.isEmpty {
                Section(tomorrow.formatted(.dateTime.month().day().weekday())) {
                    ForEach(summary.tomorrow) { event in
                        RecapEventRow(event: event)
                    }
                    if !movable.isEmpty && !summary.availableTimes().isEmpty {
                        Button(String(localized: "Summary.Plan", table: "Recap")) { planning = true }
                            .sheet(isPresented: $planning) { planner }
                    }
                }
            }
        }
        .disabled(saving)
    }

    private func row(_ reminder: ReminderItem) -> some View {
        HStack {
            Button {
                save { try await undoCoordinator.setCompleted(true, for: reminder) }
            } label: {
                Image(systemName: "circle").font(.title2).foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Checkbox.MarkCompleted \(reminder.title)", table: "Reminders"))
            .disabled(reminder.isReadOnly)
            Text(reminder.title)
            Spacer()
            if !reminder.isReadOnly {
                Button(String(localized: "Summary.Move", table: "Recap")) { move([reminder]) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
    }

    private var planner: some View {
        NavigationStack {
            List {
                Section(tomorrow.formatted(.dateTime.month().day().weekday())) {
                    ForEach(summary.tomorrow) { event in
                        RecapEventRow(event: event)
                    }
                }
                Section(String(localized: "Summary.Free", table: "Recap")) {
                    ForEach(summary.availableTimes(), id: \.self) { time in
                        Menu {
                            ForEach(movable) { reminder in
                                Button(reminder.title) {
                                    planning = false
                                    let draft = ReminderDraft(reminder).rescheduled(to: time, hasDueTime: true)
                                    save { try await undoCoordinator.updateReminder(reminder, with: draft) }
                                }
                            }
                        } label: {
                            Label(time.formatted(date: .omitted, time: .shortened), systemImage: "plus.circle")
                        }
                    }
                }
            }
            .navigationTitle(String(localized: "Summary.Plan", table: "Recap"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) { planning = false }
                }
            }
        }
    }

    private func move(_ reminders: [ReminderItem]) {
        save { try await undoCoordinator.moveReminders(reminders, toDay: tomorrow) }
    }

    private func save(_ action: @escaping () async throws -> Void) {
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            do {
                try await action()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
