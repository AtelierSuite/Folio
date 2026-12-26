import Planner
import SwiftUI

struct EventDetailPollSection: View {
    @Environment(CalendarStore.self) private var store
    @State private var networkMonitor = PollNetworkMonitor.shared
    let event: CalendarEvent

    @State private var localPoll: SchedulingPoll?
    @State private var remotePoll: DecryptedRemotePoll?
    @State private var loadErrorMessage: String?
    @State private var holdToConfirm: PollHold?
    @State private var isConfirming = false
    @State private var isSubmittingResponse = false
    @State private var isAddingResponse = false
    @State private var errorMessage: String?

    init(event: CalendarEvent) {
        self.event = event
        _localPoll = State(initialValue: SchedulingPollStore.shared.poll(for: event))
    }

    private var remoteLink: PollLink? {
        localPoll?.remoteLink ?? event.url.flatMap(PollDeepLink.parse)
    }

    private func isOfflineForRemote(_ poll: SchedulingPoll) -> Bool {
        poll.remoteLink != nil && !networkMonitor.isOnline
    }

    var body: some View {
        Group {
            if let poll = localPoll {
                localPollSections(poll)
            } else if let remotePoll {
                remotePollSections(remotePoll)
            } else if remoteLink != nil {
                Section {
                    if let loadErrorMessage {
                        Text(loadErrorMessage)
                            .foregroundStyle(.secondary)
                        Button(String(localized: "Action.Retry", table: "SchedulingPoll")) {
                            Task { await loadPoll() }
                        }
                    } else {
                        ProgressView()
                    }
                } header: {
                    Text(String(localized: "Section.Responses", table: "SchedulingPoll"))
                }
            }
        }
        .task(id: event.id) {
            await loadPoll()
        }
    }

    @ViewBuilder
    private func localPollSections(_ poll: SchedulingPoll) -> some View {
        if let confirmed = poll.holds.first(where: { $0.id == poll.confirmedHoldID }) {
            confirmedLocalSection(poll, confirmed: confirmed)
        } else {
            Section {
                localPollMatrixCard(poll)

                Button {
                    isAddingResponse = true
                } label: {
                    Label(String(localized: "Action.AddResponse", table: "SchedulingPoll"), systemImage: "plus")
                }
                .disabled(isSubmittingResponse || isOfflineForRemote(poll))
                .sheet(isPresented: $isAddingResponse) {
                    AddPollResponseSheet(holds: poll.holds) { respondent in
                        Task { await addResponse(respondent, to: poll) }
                    }
                }

                ShareLink(item: PollShareText.options(for: poll)) {
                    Label(
                        String(localized: "Action.Share", table: "SchedulingPoll"),
                        systemImage: "square.and.arrow.up"
                    )
                }
            } header: {
                Text(String(localized: "Section.Responses", table: "SchedulingPoll"))
            }
        }
    }

    private func localPollMatrixCard(_ poll: SchedulingPoll) -> some View {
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
            isConfirmDisabled: isConfirming || isOfflineForRemote(poll)
        ) { index in
            guard !isConfirming, !isOfflineForRemote(poll), poll.holds.indices.contains(index) else { return }
            holdToConfirm = poll.holds[index]
        }
        .listRowInsets(EdgeInsets())
        .alert(
            String(localized: "Alert.Confirm.Title", table: "SchedulingPoll"),
            isPresented: Binding(get: { holdToConfirm != nil }, set: { if !$0 { holdToConfirm = nil } }),
            presenting: holdToConfirm
        ) { hold in
            Button(role: .cancel) {}
            Button(String(localized: "Action.Confirm", table: "SchedulingPoll")) {
                Task { await confirm(hold) }
            }
        } message: { hold in
            let formatted = hold.startDate.formatted(date: .complete, time: .shortened)
            Text(String(
                localized: "Alert.Confirm.Message",
                defaultValue: "\(formatted)\nThe other tentative holds will be removed from your calendar.",
                table: "SchedulingPoll"
            ))
        }
        .alert(
            String(localized: "Alert.ConfirmFailed", table: "SchedulingPoll"),
            isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
        ) {
            Button(role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func confirmedLocalSection(_ poll: SchedulingPoll, confirmed: PollHold) -> some View {
        Section {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(localized: "Confirmed.Title", table: "SchedulingPoll"))
                        .font(.headline)
                    Text(confirmed.startDate.formatted(date: .complete, time: .shortened))
                        .foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
            ShareLink(item: PollShareText.confirmation(for: poll, hold: confirmed)) {
                Label(
                    String(localized: "Action.Share", table: "SchedulingPoll"),
                    systemImage: "square.and.arrow.up"
                )
            }
        } header: {
            Text(String(localized: "Section.Responses", table: "SchedulingPoll"))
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
                }
            )
            .listRowInsets(EdgeInsets())

            ShareLink(item: PollDeepLink.webURL(baseURL: PollWebClient.baseURL, link: poll.link)) {
                Label(String(localized: "Action.Share", table: "SchedulingPoll"), systemImage: "square.and.arrow.up")
            }
        } header: {
            Text(String(localized: "Section.Responses", table: "SchedulingPoll"))
        }
    }

    private func loadPoll() async {
        loadErrorMessage = nil
        localPoll = SchedulingPollStore.shared.poll(for: event)
        if let poll = localPoll {
            switch await PollHoldWriter.syncRemoteState(for: poll, store: store) {
            case .unchanged:
                break
            case let .updated(updated):
                localPoll = updated
            }
            return
        }
        guard let link = remoteLink else { return }
        let fetched: DecryptedRemotePoll
        do {
            fetched = try await PollWebClient.fetchPoll(link: link)
        } catch {
            guard !Task.isCancelled else { return }
            loadErrorMessage = error.localizedDescription
            return
        }
        if let hostToken = PollHostTokenStore.token(forPollID: link.id) {
            let reconstructed = await SchedulingPollStore.shared.reconstructPoll(
                from: fetched,
                hostToken: hostToken,
                store: store
            )
            localPoll = reconstructed
        } else {
            remotePoll = fetched
        }
    }

    private func addResponse(_ respondent: PollRespondent, to poll: SchedulingPoll) async {
        guard !isSubmittingResponse else { return }
        isSubmittingResponse = true
        defer { isSubmittingResponse = false }
        do {
            localPoll = try await PollHoldWriter.submitManualResponse(respondent, to: poll)
        } catch {
            errorMessage = error.localizedDescription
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
