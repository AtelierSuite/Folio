import Planner
import SwiftUI

struct RemotePollSheet: View {
    @Environment(CalendarStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let link: PollLink

    @State private var remotePoll: DecryptedRemotePoll?
    @State private var isLoading = true
    @State private var isWritingCalendar = false
    @State private var errorMessage: String?
    @State private var statusMessage: String?

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView()
                } else if let remotePoll {
                    content(for: remotePoll)
                } else {
                    ContentUnavailableView(
                        "Couldn't Open Poll",
                        systemImage: "exclamationmark.triangle",
                        description: Text(errorMessage ?? "")
                    )
                }
            }
            .navigationTitle(remotePoll?.payload.title ?? "Schedule Poll")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .close) { dismiss() }
                }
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
                optionsSection(for: poll)
                holdOptionsSection(for: poll)
            }
            if !poll.responses.isEmpty {
                responsesSection(for: poll)
            }
            if let statusMessage {
                Section {
                    Text(statusMessage)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func confirmedSection(poll: DecryptedRemotePoll, confirmed: RemotePollOption) -> some View {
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
            Button {
                Task { await addConfirmedEvent(poll: poll, option: confirmed) }
            } label: {
                Label { Text(verbatim: "Add to Calendar") } icon: { Image(systemName: "calendar.badge.plus") }
            }
            .disabled(isWritingCalendar)
        }
    }

    private func optionsSection(for poll: DecryptedRemotePoll) -> some View {
        Section {
            ForEach(Array(poll.payload.options.enumerated()), id: \.element.id) { index, option in
                HStack {
                    PollOptionNumber(index: index)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(option.startDate.formatted(.dateTime.weekday(.abbreviated).month().day()))
                        Text(timeRange(for: option, duration: poll.payload.duration))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(verbatim: "\(yesCount(for: option, in: poll))")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text(verbatim: "Options")
        }
    }

    private func holdOptionsSection(for poll: DecryptedRemotePoll) -> some View {
        Section {
            Button {
                Task { await holdAllOptions(poll: poll) }
            } label: {
                Label {
                    Text(verbatim: "Hold Options on Calendar")
                } icon: {
                    Image(systemName: "calendar.badge.plus")
                }
            }
            .disabled(isWritingCalendar)
        } footer: {
            Text(verbatim: "Creates tentative holds linked back to this poll via its folio:// URL.")
        }
    }

    private func responsesSection(for poll: DecryptedRemotePoll) -> some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                Grid(horizontalSpacing: 14, verticalSpacing: 10) {
                    GridRow {
                        Color.clear.frame(width: 80, height: 1).gridCellUnsizedAxes([.vertical])
                        ForEach(poll.payload.options.indices, id: \.self) { index in
                            Text(verbatim: PollOptionNumber.symbol(for: index))
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(minWidth: 44)
                        }
                    }
                    ForEach(poll.responses) { response in
                        GridRow {
                            Text(response.name)
                                .lineLimit(1)
                                .frame(minWidth: 80, alignment: .leading)
                                .gridColumnAlignment(.leading)
                            ForEach(poll.payload.options) { option in
                                PollAnswerBadge(answer: response.answers[option.id])
                                    .frame(minWidth: 44)
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        } header: {
            Text(verbatim: "Responses")
        }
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
            statusMessage = "Added to your calendar."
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
            statusMessage = "Held \(poll.payload.options.count) options on your calendar."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func yesCount(for option: RemotePollOption, in poll: DecryptedRemotePoll) -> Int {
        poll.responses.filter { $0.answers[option.id] == .available }.count
    }

    private func timeRange(for option: RemotePollOption, duration: TimeInterval) -> String {
        let startText = option.startDate.formatted(date: .omitted, time: .shortened)
        let endText = option.startDate.addingTimeInterval(duration).formatted(date: .omitted, time: .shortened)
        return "\(startText) – \(endText)"
    }
}
