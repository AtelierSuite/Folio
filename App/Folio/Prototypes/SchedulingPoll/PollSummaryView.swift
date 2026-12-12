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

    private var pageBackground: Color {
        #if os(iOS)
        Color(uiColor: .systemGroupedBackground)
        #else
        Color(nsColor: .windowBackgroundColor)
        #endif
    }

    private var cardBackground: Color {
        #if os(iOS)
        Color(uiColor: .secondarySystemGroupedBackground)
        #else
        Color(nsColor: .controlBackgroundColor)
        #endif
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let confirmedHold {
                    confirmedSection(confirmedHold)
                } else {
                    responsesSection
                    actionsSection
                }
            }
            .padding(.vertical, 16)
        }
        .background(pageBackground)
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

    private var responsesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: "Responses")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 32)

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
                totals: poll.holds.map { poll.count(of: .available, for: $0) }
            ) { index in
                guard !isConfirming, poll.holds.indices.contains(index) else { return }
                holdToConfirm = poll.holds[index]
            }

            Text(verbatim: "Tap a checkmark to confirm that time.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 32)
        }
    }

    private var actionsSection: some View {
        VStack(spacing: 0) {
            Button {
                isAddingResponse = true
            } label: {
                Label { Text(verbatim: "Add Response") } icon: { Image(systemName: "plus") }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)
                    .contentShape(.rect)
            }
            Divider().padding(.leading, 16)
            ShareLink(item: PollShareText.options(for: poll)) {
                Label { Text(verbatim: "Share") } icon: { Image(systemName: "square.and.arrow.up") }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)
                    .contentShape(.rect)
            }
        }
        .background(cardBackground, in: .rect(cornerRadius: 22))
        .padding(.horizontal, 16)
    }

    private func confirmedSection(_ hold: PollHold) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 0) {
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
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)

                Divider().padding(.leading, 16)

                ShareLink(item: PollShareText.confirmation(for: poll, hold: hold)) {
                    Label { Text(verbatim: "Share") } icon: { Image(systemName: "square.and.arrow.up") }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .contentShape(.rect)
                }
            }
            .background(cardBackground, in: .rect(cornerRadius: 22))
            .padding(.horizontal, 16)

            Text(verbatim: "The other holds were removed from your calendar.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 32)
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
