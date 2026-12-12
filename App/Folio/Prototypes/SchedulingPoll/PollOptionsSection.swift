import Planner
import SwiftUI

struct PollOptionsSection: View {
    @Environment(CalendarStore.self) private var store
    @Binding var poll: PollDraft
    let preferredStart: Date
    @State private var isSuggesting = false

    var body: some View {
        Section {
            ForEach(poll.startDates.indices, id: \.self) { index in
                DatePicker(
                    selection: $poll.startDates[index],
                    displayedComponents: [.date, .hourAndMinute]
                ) {
                    PollOptionNumber(index: index)
                }
            }
            .onDelete { poll.startDates.remove(atOffsets: $0) }
            Button {
                withAnimation { poll.addOption(after: preferredStart) }
            } label: {
                Label { Text(verbatim: "Add Option") } icon: { Image(systemName: "plus") }
            }
            Button {
                Task { await suggest() }
            } label: {
                Label { Text(verbatim: "Suggest Free Times") } icon: { Image(systemName: "sparkles") }
            }
            .disabled(isSuggesting)
        } header: {
            Text(verbatim: "Options")
        }
        Section {
            Picker(selection: $poll.duration) {
                ForEach(PollDraft.durations, id: \.self) { duration in
                    Text(Duration.seconds(duration).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated)))
                        .tag(duration)
                }
            } label: {
                Text(verbatim: "Duration")
            }
        }
    }

    private func suggest() async {
        isSuggesting = true
        defer { isSuggesting = false }
        let start = max(preferredStart, .now)
        let interval = DateInterval(start: Calendar.current.startOfDay(for: start), duration: 22 * 86400)
        let events = await store.events(in: interval)
        let suggestions = PollSlotSuggester.suggestions(
            around: poll.startDates.first ?? preferredStart,
            duration: poll.duration,
            busy: events,
            excluding: Array(poll.startDates.prefix(1))
        )
        withAnimation {
            poll.startDates = Array(poll.startDates.prefix(1)) + suggestions
        }
    }
}

struct PollOptionNumber: View {
    let index: Int

    var body: some View {
        Text(verbatim: Self.symbol(for: index))
            .font(.title3)
            .foregroundStyle(.tint)
    }

    static func symbol(for index: Int) -> String {
        let circled = ["①", "②", "③", "④", "⑤", "⑥", "⑦", "⑧", "⑨", "⑩"]
        return index < circled.count ? circled[index] : "\(index + 1)."
    }
}
