import Planner
import SwiftUI

struct RemotePollSheet: View {
    private static let guestNameDefaultsKey = "SchedulingPoll.GuestVoterName"

    @Environment(CalendarStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var networkMonitor = PollNetworkMonitor.shared
    let link: PollLink

    @State private var remotePoll: DecryptedRemotePoll?
    @State private var isLoading = true
    @State private var isWritingCalendar = false
    @State private var isSubmittingVote = false
    @State private var optionToAdd: RemotePollOption?
    @State private var errorMessage: String?
    @State private var statusMessage: String?
    @State private var savedGuestName: String
    @State private var draftGuestName: String
    @State private var draftAnswers: [String: PollAnswer] = [:]
    @State private var hasSubmittedVote = false

    init(link: PollLink) {
        self.link = link
        let storedName = UserDefaults.standard.string(forKey: Self.guestNameDefaultsKey) ?? ""
        _savedGuestName = State(initialValue: storedName)
        _draftGuestName = State(initialValue: storedName)
    }

    private var voterTokenDefaultsKey: String { "SchedulingPoll.VoterToken.\(link.id)" }
    private var voterResponseDefaultsKey: String { "SchedulingPoll.VoterResponseID.\(link.id)" }

    private var activeGuestName: String {
        let source = savedGuestName.isEmpty ? draftGuestName : savedGuestName
        return source.trimmingCharacters(in: .whitespacesAndNewlines)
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
            .alert(
                String(localized: "Alert.ActionFailed", table: "SchedulingPoll"),
                isPresented: Binding(
                    get: { remotePoll != nil && errorMessage != nil },
                    set: { if !$0 { errorMessage = nil } }
                )
            ) {
                Button(role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .task(id: link) {
            await load()
        }
    }

    private func content(for poll: DecryptedRemotePoll) -> some View {
        Form {
            if let confirmedID = poll.payload.confirmedOptionId,
               let confirmed = poll.payload.options.first(where: { $0.id == confirmedID }) {
                confirmedSection(poll: poll, confirmed: confirmed)
            } else {
                votingSection(for: poll)
            }

            responsesSection(for: poll)

            if poll.payload.confirmedOptionId == nil {
                holdOptionsSection(for: poll)
            }

            if let statusMessage {
                Section {
                    Text(statusMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func votingSection(for poll: DecryptedRemotePoll) -> some View {
        Section {
            if savedGuestName.isEmpty {
                TextField(String(localized: "AddResponse.Name", table: "SchedulingPoll"), text: $draftGuestName)
            } else {
                LabeledContent(String(localized: "AddResponse.Name", table: "SchedulingPoll"), value: savedGuestName)
            }

            ForEach(poll.payload.options) { option in
                HStack {
                    Text(option.startDate.formatted(.dateTime.weekday(.abbreviated).month().day().hour().minute()))
                        .font(.subheadline)
                    Spacer()
                    Picker(selection: answerBinding(for: option.id)) {
                        ForEach(PollAnswer.allCases, id: \.self) { answer in
                            Text(answer.localizedLabel).tag(answer)
                        }
                    } label: {
                        EmptyView()
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 160)
                }
            }

            Button {
                Task { await submitVote(for: poll) }
            } label: {
                Label(
                    String(
                        localized: hasSubmittedVote ? "Action.UpdateVote" : "Action.SubmitVote",
                        table: "SchedulingPoll"
                    ),
                    systemImage: "paperplane"
                )
            }
            .disabled(isSubmittingVote || !networkMonitor.isOnline || activeGuestName.isEmpty)
        } header: {
            Text(String(localized: "Guest.Vote", table: "SchedulingPoll"))
        }
    }

    private func confirmedSection(poll: DecryptedRemotePoll, confirmed: RemotePollOption) -> some View {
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

            Button {
                Task { await addConfirmedEvent(poll: poll, option: confirmed) }
            } label: {
                Label(
                    String(localized: "Action.AddToCalendar", table: "SchedulingPoll"),
                    systemImage: "calendar.badge.plus"
                )
            }
            .disabled(isWritingCalendar)
        }
    }

    private func responsesSection(for poll: DecryptedRemotePoll) -> some View {
        let bestIndex = bestOptionIndex(in: poll)
        return Section {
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
            .listRowInsets(EdgeInsets())
        } header: {
            Text(String(localized: "Section.Responses", table: "SchedulingPoll"))
        }
    }

    private func holdOptionsSection(for poll: DecryptedRemotePoll) -> some View {
        Section {
            Button {
                Task { await holdAllOptions(poll: poll) }
            } label: {
                Label(
                    String(localized: "Action.ReserveOnCalendar", table: "SchedulingPoll"),
                    systemImage: "calendar.badge.plus"
                )
            }
            .disabled(isWritingCalendar)
        }
    }

    private func answerBinding(for optionID: String) -> Binding<PollAnswer> {
        Binding(
            get: { draftAnswers[optionID] ?? .available },
            set: { draftAnswers[optionID] = $0 }
        )
    }
}

private extension RemotePollSheet {
    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let fetched = try await PollWebClient.fetchPoll(link: link)
            remotePoll = fetched
            hydrateGuestDraft(from: fetched)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func hydrateGuestDraft(from poll: DecryptedRemotePoll) {
        let responseID = UserDefaults.standard.string(forKey: voterResponseDefaultsKey)
        if let responseID, let mine = poll.responses.first(where: { $0.id == responseID }) {
            hasSubmittedVote = true
            draftAnswers = mine.answers
            if savedGuestName.isEmpty {
                savedGuestName = mine.name
                draftGuestName = mine.name
                UserDefaults.standard.set(mine.name, forKey: Self.guestNameDefaultsKey)
            }
        }
        for option in poll.payload.options where draftAnswers[option.id] == nil {
            draftAnswers[option.id] = .available
        }
    }

    func submitVote(for poll: DecryptedRemotePoll) async {
        let name = activeGuestName
        guard !name.isEmpty, !isSubmittingVote else { return }
        isSubmittingVote = true
        defer { isSubmittingVote = false }

        let voterToken: String
        if let existing = UserDefaults.standard.string(forKey: voterTokenDefaultsKey) {
            voterToken = existing
        } else {
            voterToken = PollCrypto.generateToken()
            UserDefaults.standard.set(voterToken, forKey: voterTokenDefaultsKey)
        }

        var resolvedAnswers: [String: PollAnswer] = [:]
        for option in poll.payload.options {
            resolvedAnswers[option.id] = draftAnswers[option.id] ?? .available
        }

        do {
            let responseID = try await PollWebClient.submitResponse(
                link: link,
                name: name,
                answers: resolvedAnswers,
                voterToken: voterToken
            )
            if savedGuestName.isEmpty {
                savedGuestName = name
                UserDefaults.standard.set(name, forKey: Self.guestNameDefaultsKey)
            }
            UserDefaults.standard.set(responseID, forKey: voterResponseDefaultsKey)
            hasSubmittedVote = true
            statusMessage = String(localized: "Guest.VoteSaved", table: "SchedulingPoll")
            remotePoll = try await PollWebClient.fetchPoll(link: link)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func addConfirmedEvent(poll: DecryptedRemotePoll, option: RemotePollOption) async {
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

    func holdAllOptions(poll: DecryptedRemotePoll) async {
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
