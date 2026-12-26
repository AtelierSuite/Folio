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
        PollResponsesMatrixCard(poll: poll, isConfirmDisabled: isConfirming || isOfflineForRemote(poll)) { hold in
            holdToConfirm = hold
        }
        .listRowInsets(EdgeInsets())
        .pollConfirmAlerts(holdToConfirm: $holdToConfirm, errorMessage: $errorMessage) { hold in
            Task { await confirm(hold) }
        }
    }

    private func confirmedLocalSection(_ poll: SchedulingPoll, confirmed: PollHold) -> some View {
        Section {
            PollConfirmedLabel(date: confirmed.startDate)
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
            PollResponsesMatrixCard(remotePoll: poll)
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
            if let saved = SchedulingPollStore.shared.poll(withID: poll.id) {
                localPoll = saved
            }
            errorMessage = error.localizedDescription
        }
    }
}
