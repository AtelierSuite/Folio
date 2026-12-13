import Planner
import SwiftUI

struct PollOptionsSection: View {
    @Environment(CalendarStore.self) private var store
    @Binding var poll: PollDraft
    let preferredStart: Date
    @State private var isSuggesting = false

    var body: some View {
        Section {
            ForEach(Array(poll.options.enumerated()), id: \.element.id) { index, option in
                DatePicker(
                    optionLabel(for: index),
                    selection: binding(for: option.id),
                    displayedComponents: [.date, .hourAndMinute]
                )
            }
            .onDelete { offsets in
                withAnimation(.snappy) {
                    poll.options.remove(atOffsets: offsets)
                }
            }
            Button {
                withAnimation(.snappy) {
                    poll.addOption(after: preferredStart)
                }
            } label: {
                Label(
                    String(localized: "Action.AddOption", table: "SchedulingPoll"),
                    systemImage: "plus"
                )
            }
            Button {
                Task { await suggest() }
            } label: {
                Label(
                    String(localized: "Action.SuggestFreeTimes", table: "SchedulingPoll"),
                    systemImage: "sparkles"
                )
            }
            .disabled(isSuggesting)
        } header: {
            Text(String(localized: "Section.Options", table: "SchedulingPoll"))
        }
        .animation(.snappy, value: poll.options.map(\.id))

        Section {
            Picker(selection: $poll.duration) {
                ForEach(PollDraft.durations, id: \.self) { duration in
                    Text(Duration.seconds(duration).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated)))
                        .tag(duration)
                }
            } label: {
                Text(String(localized: "Field.Duration", table: "SchedulingPoll"))
            }

            Picker(selection: $poll.expiryDays) {
                ForEach(PollDraft.expiryDayOptions, id: \.self) { days in
                    Text(expiryLabel(for: days)).tag(days)
                }
            } label: {
                Text(String(localized: "Field.Expiry", table: "SchedulingPoll"))
            }
        }
    }

    private func optionLabel(for index: Int) -> String {
        String(localized: "Option.Label", defaultValue: "Option \(index + 1)", table: "SchedulingPoll")
    }

    private func expiryLabel(for days: Int) -> String {
        if days == 1 {
            return String(localized: "Expiry.OneDay", table: "SchedulingPoll")
        }
        return String(
            localized: "Expiry.DaysFormat",
            defaultValue: "\(days) days after last option",
            table: "SchedulingPoll"
        )
    }

    private func binding(for optionID: UUID) -> Binding<Date> {
        Binding(
            get: {
                poll.options.first { $0.id == optionID }?.startDate ?? preferredStart
            },
            set: { newDate in
                if let index = poll.options.firstIndex(where: { $0.id == optionID }) {
                    poll.options[index].startDate = newDate
                }
            }
        )
    }

    private func suggest() async {
        isSuggesting = true
        defer { isSuggesting = false }
        let anchor = poll.options.first?.startDate ?? preferredStart
        let start = max(anchor, .now)
        let interval = DateInterval(start: Calendar.current.startOfDay(for: start), duration: 22 * 86400)
        let events = await store.backgroundEvents(in: interval)
        let kept = Array(poll.options.prefix(1))
        let suggestions = PollSlotSuggester.suggestions(
            around: anchor,
            duration: poll.duration,
            busy: events,
            excluding: kept.map(\.startDate)
        )
        let newOptions = suggestions.map { PollOptionDraft(startDate: $0) }
        withAnimation(.snappy) {
            poll.options = kept + newOptions
        }
    }
}
