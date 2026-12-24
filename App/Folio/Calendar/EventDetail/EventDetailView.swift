import Planner
import SwiftUI

struct EventDetailView: View {
    @Environment(CalendarStore.self) private var store
    @Environment(UndoCoordinator.self) private var undoCoordinator
    @Environment(\.dismiss) private var dismiss
    @AppStorage(TimelineSettings.compactsMultiDayEventsKey) private var compactsMultiDayEvents = false
    @State private var event: CalendarEvent
    @State private var draft: EventDraft?
    @State private var openedReminder: ReminderItem?
    @State private var associatedReminders: [ReminderItem] = []
    @State private var duplicates: [CalendarEvent] = []
    @State private var isEditing = false
    @State private var errorMessage: String?
    @State private var pendingRefresh: PendingRefresh?
    @State private var networkMonitor = PollNetworkMonitor.shared

    init(event: CalendarEvent) {
        _event = State(initialValue: event)
    }

    private var eventCalendar: PlannerCalendar? {
        store.calendar(withIdentifier: event.calendarIdentifier)
    }

    private var isActiveHoldEvent: Bool {
        SchedulingPollStore.shared.isActiveHoldEvent(event)
    }

    private var isDeleteDisabled: Bool {
        isActiveHoldEvent && event.url.flatMap(PollDeepLink.parse) != nil && !networkMonitor.isOnline
    }

    var body: some View {
        NavigationStack {
            Form {
                EventDetailHeader(event: event, recurrence: draft?.recurrence, eventCalendar: eventCalendar)
                #if os(iOS)
                if let contactIdentifier = event.birthdayContactIdentifier {
                    BirthdayContactSection(event: event, contactIdentifier: contactIdentifier)
                }
                #endif
                if let meetingLink = event.meetingLink {
                    EventDetailJoinSection(link: meetingLink)
                }
                EventResponseSection(event: event) {
                    pendingRefresh = PendingRefresh(reference: event.reference, date: event.startDate)
                }
                if let location = draft?.location {
                    EventDetailLocationSection(location: location)
                }
                EventDetailPollSection(event: event)
                EventDetailInfoSection(event: event, draft: draft)
                if !associatedReminders.isEmpty {
                    AssociatedRemindersSection(eventStart: event.startDate, reminders: associatedReminders) {
                        openedReminder = $0
                    }
                }
                EventDetailDuplicatesSection(duplicates: duplicates, onSelect: show)
                EventDetailAttendeesSection(event: event)
                Section(String(localized: "Field.Notes", table: "EventEditor")) {
                    EventLinkedNoteButton(event: event) { dismiss() }
                }
                EventCountdownSection(event: event)
                if event.isReadOnly {
                    EventDetailReadOnlySection(event: event, calendar: eventCalendar)
                }
                #if os(iOS)
                if !event.isReadOnly {
                    Section {
                        deleteButton
                    }
                }
                #endif
            }
            .formStyle(.grouped)
            .navigationTitle(String(localized: "Detail.Title", table: "EventEditor"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { toolbar }
            .alert(
                String(localized: "Detail.DeleteFailed", table: "EventEditor"),
                isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
            ) {
                Button(String(localized: "OK", table: "EventEditor"), role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
            .sheet(item: $openedReminder) { reminder in
                ReminderEditorView(reminder: reminder)
            }
            .sheet(isPresented: $isEditing) {
                if let draft {
                    EventEditorView(event: event, draft: draft) { reference, savedDraft in
                        pendingRefresh = PendingRefresh(reference: reference, date: savedDraft.startDate)
                    }
                }
            }
        }
        .undoToastHost()
        .onScreenEntity(event)
        #if os(macOS)
        .onExitCommand { dismiss() }
        .frame(minWidth: 440, idealWidth: 480, minHeight: 520, idealHeight: 640)
        #endif
        .task(id: LoadKey(
            revision: store.contentRevision,
            eventIdentifier: event.id,
            pendingRefresh: pendingRefresh,
            compactsMultiDayEvents: compactsMultiDayEvents
        )) {
            await reload()
            guard !Task.isCancelled else { return }
            let reminders = await store.associatedReminders(
                for: event, compactsMultiDayEvents: compactsMultiDayEvents
            )
            guard !Task.isCancelled else { return }
            associatedReminders = reminders
        }
    }

    private var deleteButton: some View {
        EventDetailDeleteButton(event: event) { span in
            Task { await delete(span: span) }
        }
        .disabled(isDeleteDisabled)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        #if os(macOS)
        if !event.isReadOnly {
            ToolbarItem(placement: .destructiveAction) {
                deleteButton
            }
        }
        // A sheet on macOS puts the cancellation item before the confirmation item, so Edit takes that slot.
        if !event.isReadOnly && !isActiveHoldEvent {
            ToolbarItem(placement: .cancellationAction) {
                editButton
                    .keyboardShortcut("e", modifiers: .command)
            }
        }
        ToolbarItem(placement: .confirmationAction) {
            doneButton
        }
        #else
        if !event.isReadOnly && !isActiveHoldEvent {
            ToolbarItem(placement: .primaryAction) {
                editButton
            }
            ToolbarSpacer(.fixed, placement: .primaryAction)
        }
        ToolbarItem(placement: .confirmationAction) {
            doneButton
        }
        #endif
    }

    private var doneButton: some View {
        Button(role: .confirm) {
            dismiss()
        }
    }

    private var editButton: some View {
        Button(String(localized: "Detail.Edit", table: "EventEditor")) {
            isEditing = true
        }
        .disabled(draft == nil)
    }

    /// Saving can give the event a new identifier (detaching or splitting a series), so a pending
    /// refresh finds the saved event before the draft is reloaded.
    private func reload() async {
        if let pendingRefresh {
            let updated = await store.event(matching: pendingRefresh.reference, near: pendingRefresh.date)
            guard !Task.isCancelled else { return }
            self.pendingRefresh = nil
            if let updated {
                let hasNewIdentifier = updated.id != event.id
                event = updated
                if hasNewIdentifier { return }
            }
        }
        let currentEvent = event
        async let loadedDuplicates = store.duplicates(of: currentEvent)
        do {
            async let loadedDraft = store.eventDraft(for: currentEvent)
            let resolvedDraft = try await loadedDraft
            let resolvedDuplicates = await loadedDuplicates
            guard !Task.isCancelled else { return }
            duplicates = resolvedDuplicates
            draft = resolvedDraft
        } catch {
            let resolvedDuplicates = await loadedDuplicates
            let isGone = await store.event(matching: currentEvent.reference, near: currentEvent.startDate) == nil
            guard !Task.isCancelled else { return }
            duplicates = resolvedDuplicates
            if isGone && pendingRefresh == nil {
                dismiss()
            }
        }
    }

    private func show(_ duplicate: CalendarEvent) {
        draft = nil
        associatedReminders = []
        event = duplicate
    }

    private func delete(span: EventEditSpan) async {
        do {
            if let poll = SchedulingPollStore.shared.activePoll(for: event) {
                await undoCoordinator.commitPending()
                try await PollHoldWriter.deletePoll(poll, deleting: event, store: store)
            } else if let link = event.url.flatMap(PollDeepLink.parse),
                      let hostToken = PollHostTokenStore.token(forPollID: link.id) {
                await undoCoordinator.commitPending()
                try await PollHoldWriter.deleteSyncedHoldEvent(event, link: link, hostToken: hostToken, store: store)
            } else {
                try await undoCoordinator.deleteEvent(event, span: span)
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private struct LoadKey: Equatable {
        let revision: Int
        let eventIdentifier: String
        let pendingRefresh: PendingRefresh?
        let compactsMultiDayEvents: Bool
    }

    private struct PendingRefresh: Equatable {
        let reference: CalendarItemReference
        let date: Date
    }
}
