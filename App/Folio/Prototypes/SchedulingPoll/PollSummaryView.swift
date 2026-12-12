import Planner
import SwiftUI

struct PollSummaryView: View {
    @Environment(CalendarStore.self) private var store
    @State private var poll: SchedulingPoll
    @State private var holdToConfirm: PollHold?
    @State private var errorMessage: String?

    init(poll: SchedulingPoll) {
        _poll = State(initialValue: poll)
    }

    private var confirmedHold: PollHold? {
        poll.holds.first { $0.id == poll.confirmedHoldID }
    }

    var body: some View {
        Form {
            if let confirmedHold {
                confirmedSection(confirmedHold)
            } else {
                optionsSection
                PollResponsesSection(poll: $poll)
                Section {
                    ShareLink(item: PollShareText.options(for: poll)) {
                        Label { Text(verbatim: "Share Options") } icon: { Image(systemName: "square.and.arrow.up") }
                    }
                } footer: {
                    Text(PollShareText.options(for: poll))
                        .font(.footnote.monospaced())
                        .padding(.top, 4)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(poll.title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onChange(of: poll) { _, newValue in
            SchedulingPollStore.shared.save(newValue)
        }
        .confirmationDialog(
            Text(verbatim: "Confirm this time?"),
            isPresented: Binding(get: { holdToConfirm != nil }, set: { if !$0 { holdToConfirm = nil } }),
            presenting: holdToConfirm
        ) { hold in
            Button {
                Task { await confirm(hold) }
            } label: {
                Text(verbatim: "Confirm and Remove Other Holds")
            }
        } message: { hold in
            Text(hold.startDate.formatted(date: .complete, time: .shortened))
        }
        .alert(
            Text(verbatim: "Couldn't Confirm"),
            isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
        ) {
            Button(role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var optionsSection: some View {
        Section {
            ForEach(Array(poll.holds.enumerated()), id: \.element.id) { index, hold in
                Button {
                    holdToConfirm = hold
                } label: {
                    PollHoldRow(index: index, hold: hold, poll: poll)
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text(verbatim: "Options")
        } footer: {
            Text(verbatim: "Tap an option to confirm it.")
        }
    }

    private func confirmedSection(_ hold: PollHold) -> some View {
        Section {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: "Confirmed")
                        .font(.headline)
                    Text(hold.startDate.formatted(date: .complete, time: .shortened))
                        .foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
            ShareLink(item: PollShareText.confirmation(for: poll, hold: hold)) {
                Label { Text(verbatim: "Share Confirmation") } icon: { Image(systemName: "square.and.arrow.up") }
            }
        } footer: {
            Text(verbatim: "The other holds were removed from your calendar.")
        }
    }

    private func confirm(_ hold: PollHold) async {
        do {
            poll = try await PollHoldWriter.confirm(hold, in: poll, store: store)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct PollHoldRow: View {
    let index: Int
    let hold: PollHold
    let poll: SchedulingPoll

    private var isBest: Bool { hold.id == poll.bestHoldID }

    private var timeRange: String {
        let end = hold.startDate.addingTimeInterval(poll.duration)
        let startText = hold.startDate.formatted(date: .omitted, time: .shortened)
        return startText + " – " + end.formatted(date: .omitted, time: .shortened)
    }

    var body: some View {
        HStack(spacing: 12) {
            PollOptionNumber(index: index)
            VStack(alignment: .leading, spacing: 2) {
                Text(hold.startDate.formatted(.dateTime.weekday(.abbreviated).month().day()))
                    .font(.body.weight(isBest ? .semibold : .regular))
                Text(timeRange)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if !poll.respondents.isEmpty {
                HStack(spacing: 8) {
                    ForEach(PollAnswer.allCases, id: \.self) { answer in
                        Text(verbatim: "\(answer.symbol)\(poll.count(of: answer, for: hold))")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if isBest {
                Image(systemName: "star.fill")
                    .foregroundStyle(.yellow)
            }
        }
        .contentShape(.rect)
    }
}
