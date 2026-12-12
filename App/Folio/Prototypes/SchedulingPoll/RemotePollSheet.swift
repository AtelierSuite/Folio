import Planner
import SwiftUI

struct RemotePollSheet: View {
    @Environment(CalendarStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let link: PollLink

    @State private var remotePoll: DecryptedRemotePoll?
    @State private var isLoading = true
    @State private var isWritingCalendar = false
    @State private var optionToAdd: RemotePollOption?
    @State private var errorMessage: String?
    @State private var statusMessage: String?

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
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView()
                } else if let remotePoll {
                    content(for: remotePoll)
                } else {
                    ContentUnavailableView(
                        String(localized: "Remote.OpenFailed", table: "SchedulingPoll"),
                        systemImage: "exclamationmark.triangle",
                        description: Text(errorMessage ?? "")
                    )
                }
            }
            .navigationTitle(remotePoll?.payload.title ?? String(localized: "Remote.Title", table: "SchedulingPoll"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) { dismiss() }
                }
            }
            .alert(
                String(localized: "Alert.AddTime.Title", table: "SchedulingPoll"),
                isPresented: Binding(get: { optionToAdd != nil }, set: { if !$0 { optionToAdd = nil } }),
                presenting: optionToAdd
            ) { option in
                Button(role: .cancel) {}
                Button(String(localized: "Action.Add", table: "SchedulingPoll")) {
                    if let remotePoll {
                        Task { await addConfirmedEvent(poll: remotePoll, option: option) }
                    }
                }
            } message: { option in
                Text(option.startDate.formatted(date: .complete, time: .shortened))
            }
        }
        .task(id: link) {
            await load()
        }
    }

    private func content(for poll: DecryptedRemotePoll) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let confirmedID = poll.payload.confirmedOptionId,
                   let confirmed = poll.payload.options.first(where: { $0.id == confirmedID }) {
                    confirmedSection(poll: poll, confirmed: confirmed)
                }

                responsesSection(for: poll)

                if poll.payload.confirmedOptionId == nil {
                    holdOptionsSection(for: poll)
                }

                if let statusMessage {
                    Text(statusMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 32)
                }
            }
            .padding(.vertical, 16)
        }
        .background(pageBackground)
    }

    private func confirmedSection(poll: DecryptedRemotePoll, confirmed: RemotePollOption) -> some View {
        VStack(spacing: 0) {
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
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)

            Divider().padding(.leading, 16)

            Button {
                Task { await addConfirmedEvent(poll: poll, option: confirmed) }
            } label: {
                Label(
                    String(localized: "Action.AddToCalendar", table: "SchedulingPoll"),
                    systemImage: "calendar.badge.plus"
                )
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)
                    .contentShape(.rect)
            }
            .disabled(isWritingCalendar)
        }
        .background(cardBackground, in: .rect(cornerRadius: 22))
        .padding(.horizontal, 16)
    }

    private func responsesSection(for poll: DecryptedRemotePoll) -> some View {
        let bestIndex = bestOptionIndex(in: poll)
        return VStack(alignment: .leading, spacing: 8) {
            Text(String(localized: "Section.Responses", table: "SchedulingPoll"))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 32)

            PollResponsesMatrixCard(
                optionDates: poll.payload.options.map(\.startDate),
                bestOptionIndex: bestIndex,
                rows: poll.responses.map { response in
                    PollResponseMatrixRow(
                        id: response.id,
                        name: response.name,
                        answers: poll.payload.options.map { response.answers[$0.id] }
                    )
                },
                totals: poll.payload.options.map { yesCount(for: $0, in: poll) },
                onConfirmOption: poll.payload.confirmedOptionId == nil ? { index in
                    guard poll.payload.options.indices.contains(index) else { return }
                    optionToAdd = poll.payload.options[index]
                } : nil
            )
        }
    }

    private func holdOptionsSection(for poll: DecryptedRemotePoll) -> some View {
        Button {
            Task { await holdAllOptions(poll: poll) }
        } label: {
            Label(
                String(localized: "Action.ReserveOnCalendar", table: "SchedulingPoll"),
                systemImage: "calendar.badge.plus"
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .contentShape(.rect)
        }
        .disabled(isWritingCalendar)
        .background(cardBackground, in: .rect(cornerRadius: 22))
        .padding(.horizontal, 16)
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            remotePoll = try await PollWebClient.fetchPoll(link: link)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func addConfirmedEvent(poll: DecryptedRemotePoll, option: RemotePollOption) async {
        guard let calendarId = store.defaultEventCalendarIdentifier else { return }
        isWritingCalendar = true
        defer { isWritingCalendar = false }
        var draft = EventDraft(
            title: poll.payload.title,
            calendarIdentifier: calendarId,
            startDate: option.startDate,
            endDate: option.startDate.addingTimeInterval(poll.payload.duration),
            alerts: [.defaultAlert(isAllDay: false)],
            url: PollDeepLink.url(for: poll.link)
        )
        if let locationTitle = poll.payload.location, !locationTitle.isEmpty {
            draft.location = EventLocation(title: locationTitle)
        }
        do {
            _ = try await store.createEvent(draft)
            statusMessage = String(localized: "Remote.AddedStatus", table: "SchedulingPoll")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func holdAllOptions(poll: DecryptedRemotePoll) async {
        guard let calendarId = store.defaultEventCalendarIdentifier else { return }
        isWritingCalendar = true
        defer { isWritingCalendar = false }
        var draft = EventDraft(
            title: poll.payload.title,
            calendarIdentifier: calendarId,
            startDate: poll.payload.options.first?.startDate ?? .now,
            endDate: (poll.payload.options.first?.startDate ?? .now).addingTimeInterval(poll.payload.duration),
            url: PollDeepLink.url(for: poll.link)
        )
        if let locationTitle = poll.payload.location, !locationTitle.isEmpty {
            draft.location = EventLocation(title: locationTitle)
        }
        var pollDraft = PollDraft()
        pollDraft.isPolling = true
        pollDraft.duration = poll.payload.duration
        pollDraft.startDates = poll.payload.options.map(\.startDate)
        do {
            _ = try await PollHoldWriter.createHolds(
                for: draft,
                poll: pollDraft,
                in: store,
                existingLink: poll.link
            )
            statusMessage = String(
                localized: "Remote.ReservedStatus",
                defaultValue: "Reserved \(poll.payload.options.count) options on your calendar.",
                table: "SchedulingPoll"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private extension RemotePollSheet {
    func yesCount(for option: RemotePollOption, in poll: DecryptedRemotePoll) -> Int {
        poll.responses.filter { $0.answers[option.id] == .available }.count
    }

    func bestOptionIndex(in poll: DecryptedRemotePoll) -> Int? {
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
