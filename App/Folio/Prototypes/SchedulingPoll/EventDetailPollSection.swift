import Planner
import SwiftUI

struct EventDetailPollSection: View {
    @Environment(CalendarStore.self) private var store
    let event: CalendarEvent

    @State private var localPoll: SchedulingPoll?
    @State private var remotePoll: DecryptedRemotePoll?
    @State private var isLoadingRemote = false
    @State private var holdToConfirm: PollHold?
    @State private var isConfirming = false
    @State private var isAddingResponse = false
    @State private var errorMessage: String?

    init(event: CalendarEvent) {
        self.event = event
        _localPoll = State(initialValue: SchedulingPollStore.shared.poll(containing: event.reference))
    }

    private var remoteLink: PollLink? {
        localPoll?.remoteLink ?? event.url.flatMap(PollDeepLink.parse)
    }

    var body: some View {
        Group {
            if let poll = localPoll {
                localPollSections(poll)
            } else if let remotePoll {
                remotePollSections(remotePoll)
            } else if remoteLink != nil {
                Section {
                    ProgressView()
                } header: {
                    Text(verbatim: "Responses")
                }
            }
        }
        .task(id: event.id) {
            await loadPoll()
        }
        .sheet(isPresented: $isAddingResponse) {
            if let poll = localPoll {
                AddPollResponseSheet(holds: poll.holds) { respondent in
                    var updated = poll
                    updated.respondents.append(respondent)
                    localPoll = updated
                    SchedulingPollStore.shared.save(updated)
                }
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

    @ViewBuilder
    private func localPollSections(_ poll: SchedulingPoll) -> some View {
        if let confirmed = poll.holds.first(where: { $0.id == poll.confirmedHoldID }) {
            Section {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: "Confirmed")
                            .font(.headline)
                        Text(confirmed.startDate.formatted(date: .complete, time: .shortened))
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
                ShareLink(item: PollShareText.confirmation(for: poll, hold: confirmed)) {
                    Label { Text(verbatim: "Share") } icon: { Image(systemName: "square.and.arrow.up") }
                }
            } header: {
                Text(verbatim: "Responses")
            }
        } else {
            Section {
                PollResponsesMatrixCard(
                    optionDates: poll.holds.map(\.startDate),
                    bestOptionIndex: poll.holds.firstIndex { $0.id == poll.bestHoldID },
                    rows: poll.respondents.map { respondent in
                        PollResponseMatrixRow(
                            id: respondent.id.uuidString,
                            name: respondent.name,
                            answers: poll.holds.map { respondent.answers[$0.id] }
                        )
                    },
                    totals: poll.holds.map { poll.count(of: .available, for: $0) },
                    inlineInForm: true
                ) { index in
                    guard !isConfirming, poll.holds.indices.contains(index) else { return }
                    holdToConfirm = poll.holds[index]
                }
                .listRowInsets(EdgeInsets())

                Button {
                    isAddingResponse = true
                } label: {
                    Label { Text(verbatim: "Add Response") } icon: { Image(systemName: "plus") }
                }

                ShareLink(item: PollShareText.options(for: poll)) {
                    Label { Text(verbatim: "Share") } icon: { Image(systemName: "square.and.arrow.up") }
                }
            } header: {
                Text(verbatim: "Responses")
            }
        }
    }

    private func remotePollSections(_ poll: DecryptedRemotePoll) -> some View {
        Section {
            PollResponsesMatrixCard(
                optionDates: poll.payload.options.map(\.startDate),
                bestOptionIndex: bestOptionIndex(in: poll),
                rows: poll.responses.map { response in
                    PollResponseMatrixRow(
                        id: response.id,
                        name: response.name,
                        answers: poll.payload.options.map { response.answers[$0.id] }
                    )
                },
                totals: poll.payload.options.map { option in
                    poll.responses.filter { $0.answers[option.id] == .available }.count
                },
                inlineInForm: true
            )
            .listRowInsets(EdgeInsets())

            ShareLink(item: PollDeepLink.webURL(baseURL: PollWebClient.baseURL, link: poll.link)) {
                Label { Text(verbatim: "Share") } icon: { Image(systemName: "square.and.arrow.up") }
            }
        } header: {
            Text(verbatim: "Responses")
        }
    }

    private func loadPoll() async {
        localPoll = SchedulingPollStore.shared.poll(containing: event.reference)
        guard let link = remoteLink,
              let fetched = try? await PollWebClient.fetchPoll(link: link) else { return }
        if var poll = localPoll {
            let optionDates = Dictionary(uniqueKeysWithValues: fetched.payload.options.map { ($0.id, $0.startDate) })
            let mapped: [PollRespondent] = fetched.responses.map { response in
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
                localPoll = poll
                SchedulingPollStore.shared.save(poll)
            }
        } else {
            remotePoll = fetched
        }
    }

    private func confirm(_ hold: PollHold) async {
        guard let poll = localPoll, !isConfirming else { return }
        isConfirming = true
        defer { isConfirming = false }
        do {
            localPoll = try await PollHoldWriter.confirm(hold, in: poll, store: store)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func bestOptionIndex(in poll: DecryptedRemotePoll) -> Int? {
        guard !poll.responses.isEmpty else { return nil }
        var bestIndex: Int?
        var bestScore = 0
        for (index, option) in poll.payload.options.enumerated() {
            let score = poll.responses.reduce(0) { sum, response in
                switch response.answers[option.id] {
                case .available: sum + 2
                case .maybe: sum + 1
                case .unavailable: sum - 3
                case nil: sum
                }
            }
            if score > bestScore {
                bestScore = score
                bestIndex = index
            }
        }
        return bestIndex
    }
}
