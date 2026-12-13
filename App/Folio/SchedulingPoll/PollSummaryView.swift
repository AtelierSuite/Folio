import Planner
import SwiftUI

struct PollSummaryView: View {
    @Environment(CalendarStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var networkMonitor = PollNetworkMonitor.shared
    @State private var poll: SchedulingPoll
    @State private var holdToConfirm: PollHold?
    @State private var errorMessage: String?
    @State private var isConfirming = false
    @State private var isSubmittingResponse = false
    @State private var isAddingResponse = false
    @State private var isConfirmingDelete = false
    @State private var isDeleting = false

    init(poll: SchedulingPoll) {
        _poll = State(initialValue: poll)
    }

    private var confirmedHold: PollHold? {
        poll.holds.first { $0.id == poll.confirmedHoldID }
    }

    private var isOfflineForRemote: Bool {
        poll.remoteLink != nil && !networkMonitor.isOnline
    }

    var body: some View {
        Form {
            if let confirmedHold {
                confirmedSection(confirmedHold)
            } else {
                responsesSection
                actionsSection
                deleteSection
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
                Task { await addResponse(respondent) }
            }
        }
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
        .alert(
            String(localized: "Alert.DeletePoll.Title", table: "SchedulingPoll"),
            isPresented: $isConfirmingDelete
        ) {
            Button(role: .cancel) {}
            Button(String(localized: "Action.DeletePoll", table: "SchedulingPoll"), role: .destructive) {
                Task { await deletePoll() }
            }
        } message: {
            Text(String(localized: "Alert.DeletePoll.Message", table: "SchedulingPoll"))
        }
    }

    private var responsesSection: some View {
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
                isConfirmDisabled: isConfirming || isOfflineForRemote
            ) { index in
                guard !isConfirming, !isOfflineForRemote, poll.holds.indices.contains(index) else { return }
                holdToConfirm = poll.holds[index]
            }
            .listRowInsets(EdgeInsets())
        } header: {
            Text(String(localized: "Section.Responses", table: "SchedulingPoll"))
        } footer: {
            Text(String(localized: "Responses.Footer", table: "SchedulingPoll"))
        }
    }

    private var actionsSection: some View {
        Section {
            Button {
                isAddingResponse = true
            } label: {
                Label(String(localized: "Action.AddResponse", table: "SchedulingPoll"), systemImage: "plus")
            }
            .disabled(isSubmittingResponse || isOfflineForRemote)
            ShareLink(item: PollShareText.options(for: poll)) {
                Label(String(localized: "Action.Share", table: "SchedulingPoll"), systemImage: "square.and.arrow.up")
            }
        }
    }

    private var deleteSection: some View {
        Section {
            Button(String(localized: "Action.DeletePoll", table: "SchedulingPoll"), role: .destructive) {
                isConfirmingDelete = true
            }
            .disabled(isDeleting || isOfflineForRemote)
        }
    }

    private func confirmedSection(_ hold: PollHold) -> some View {
        Section {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(localized: "Confirmed.Title", table: "SchedulingPoll"))
                        .font(.headline)
                    Text(hold.startDate.formatted(date: .complete, time: .shortened))
                        .foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }

            ShareLink(item: PollShareText.confirmation(for: poll, hold: hold)) {
                Label(
                    String(localized: "Action.Share", table: "SchedulingPoll"),
                    systemImage: "square.and.arrow.up"
                )
            }
        } footer: {
            Text(String(localized: "Confirmed.Footer", table: "SchedulingPoll"))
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

    private func addResponse(_ respondent: PollRespondent) async {
        guard !isSubmittingResponse else { return }
        isSubmittingResponse = true
        defer { isSubmittingResponse = false }
        do {
            poll = try await PollHoldWriter.submitManualResponse(respondent, to: poll)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deletePoll() async {
        guard !isDeleting else { return }
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await PollHoldWriter.deletePoll(poll, store: store)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func syncRemoteResponses() async {
        switch await PollHoldWriter.syncRemoteState(for: poll, store: store) {
        case .unchanged:
            break
        case let .updated(updated):
            poll = updated
        case .deletedRemotely:
            dismiss()
        }
    }
}
