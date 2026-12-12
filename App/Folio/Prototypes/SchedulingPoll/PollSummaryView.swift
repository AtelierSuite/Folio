import Planner
import SwiftUI

struct PollSummaryView: View {
    @Environment(CalendarStore.self) private var store
    @State private var poll: SchedulingPoll
    @State private var holdToConfirm: PollHold?
    @State private var errorMessage: String?
    @State private var isConfirming = false
    @State private var isAddingResponse = false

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
                PollResponsesSection(poll: poll) {
                    isAddingResponse = true
                }
                Section {
                    ShareLink(item: PollShareText.options(for: poll)) {
                        Label { Text(verbatim: "Share") } icon: { Image(systemName: "square.and.arrow.up") }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(poll.title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .refreshable {
            await syncRemoteResponses()
        }
        .task {
            await syncRemoteResponses()
        }
        .onChange(of: poll) { _, newValue in
            SchedulingPollStore.shared.save(newValue)
        }
        .sheet(isPresented: $isAddingResponse) {
            AddPollResponseSheet(holds: poll.holds) { respondent in
                poll.respondents.append(respondent)
            }
        }
        .alert(
            Text(verbatim: "Confirm this time?"),
            isPresented: Binding(get: { holdToConfirm != nil }, set: { if !$0 { holdToConfirm = nil } }),
            presenting: holdToConfirm
        ) { hold in
            Button(role: .cancel) {}
            Button {
                Task { await confirm(hold) }
            } label: {
                Text(verbatim: "Confirm")
            }
        } message: { hold in
            Text(
                "\(hold.startDate.formatted(date: .complete, time: .shortened))\n"
                    + "The other tentative holds will be removed from your calendar."
            )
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
                .disabled(isConfirming)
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
                Label { Text(verbatim: "Share") } icon: { Image(systemName: "square.and.arrow.up") }
            }
        } footer: {
            Text(verbatim: "The other holds were removed from your calendar.")
        }
    }

    private func confirm(_ hold: PollHold) async {
        guard !isConfirming else { return }
        isConfirming = true
        defer { isConfirming = false }
        do {
            poll = try await PollHoldWriter.confirm(hold, in: poll, store: store)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func syncRemoteResponses() async {
        guard let link = poll.remoteLink,
              let remote = try? await PollWebClient.fetchPoll(link: link) else { return }
        let optionDates = Dictionary(uniqueKeysWithValues: remote.payload.options.map { ($0.id, $0.startDate) })
        let mapped: [PollRespondent] = remote.responses.map { response in
            var answers: [UUID: PollAnswer] = [:]
            for (optionID, answer) in response.answers {
                if let date = optionDates[optionID],
                   let hold = poll.holds.first(where: { abs($0.startDate.timeIntervalSince(date)) < 60 }) {
                    answers[hold.id] = answer
                }
            }
            return PollRespondent(id: UUID(), name: response.name, answers: answers)
        }
        if !mapped.isEmpty {
            poll.respondents = mapped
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
        HStack(spacing: 10) {
            Text(verbatim: "\(index + 1)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.tertiary)
                .frame(width: 18, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(hold.startDate.formatted(.dateTime.weekday(.abbreviated).month().day()))
                    .font(.body.weight(isBest ? .semibold : .regular))
                Text(timeRange)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if !poll.respondents.isEmpty {
                Text(poll.count(of: .available, for: hold), format: .number)
                    .font(.subheadline.monospacedDigit().weight(isBest ? .semibold : .regular))
                    .foregroundStyle(isBest ? Color.accentColor : .secondary)
            }
            Image(systemName: "star.fill")
                .foregroundStyle(.yellow)
                .opacity(isBest ? 1 : 0)
        }
        .contentShape(.rect)
    }
}
