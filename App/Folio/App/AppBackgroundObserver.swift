import Foundation
import Observation
import Planner
import WidgetKit

@MainActor
final class AppBackgroundObserver {
    struct Dependencies {
        let calendarStore: CalendarStore
        let notesLibrary: NotesLibrary
        let searchIndexer: SearchIndexer
        let noteLinkMaintenance: NoteLinkMaintenance
        let countdowns: EventCountdownManager
        let recapCenter: RecapCenter
        let workWeek: WorkWeekPreferences
    }

    private var tasks: [Task<Void, Never>] = []

    func startIfNeeded(_ dependencies: Dependencies) {
        guard tasks.isEmpty else { return }
        let calendarStore = dependencies.calendarStore
        let notesLibrary = dependencies.notesLibrary
        let searchIndexer = dependencies.searchIndexer
        let noteLinkMaintenance = dependencies.noteLinkMaintenance
        let countdowns = dependencies.countdowns
        let recapCenter = dependencies.recapCenter
        let workWeek = dependencies.workWeek

        tasks = [
            observeDebounced(
                delay: .milliseconds(250),
                read: { calendarStore.eventKitRevision },
                action: { _ in await searchIndexer.reindexCalendar() }
            ),
            observeDebounced(
                delay: .milliseconds(200),
                read: { notesLibrary.notes },
                action: { notes in await searchIndexer.updateNotes(notes) }
            ),
            observeDebounced(
                delay: .milliseconds(500),
                read: { calendarStore.widgetRevision },
                action: { _ in WidgetCenter.shared.reloadAllTimelines() }
            ),
            observeDebounced(
                delay: .milliseconds(250),
                read: {
                    DigestTrigger(revision: calendarStore.eventKitRevision, notes: notesLibrary.linkedNotes)
                },
                action: { _ in
                    await Self.publishEventNoteDigests(from: notesLibrary, events: calendarStore)
                }
            ),
            observeDebounced(
                delay: .milliseconds(150),
                read: {
                    RecapTrigger(revision: calendarStore.eventKitRevision, workdays: workWeek.workdays)
                },
                action: { _ in await recapCenter.reschedule() }
            ),
            observeLatest(
                read: { calendarStore.eventKitRevision },
                action: { _ in await countdowns.reconcile() }
            ),
            observeLatest(
                read: { calendarStore.eventKitRevision },
                action: { _ in await noteLinkMaintenance.checkLinkedEvents() }
            )
        ]
    }

    private func observeDebounced<Value: Equatable & Sendable>(
        delay: Duration,
        read: @escaping @MainActor () -> Value,
        action: @escaping @MainActor (Value) async -> Void
    ) -> Task<Void, Never> {
        let stream = Observations(read)
        return Task {
            var pending: Task<Void, Never>?
            var previousValue: Value?
            for await value in stream {
                if previousValue == value { continue }
                previousValue = value
                pending?.cancel()
                pending = Task {
                    try? await Task.sleep(for: delay)
                    guard !Task.isCancelled else { return }
                    await action(value)
                }
            }
            pending?.cancel()
        }
    }

    private func observeLatest<Value: Equatable & Sendable>(
        read: @escaping @MainActor () -> Value,
        action: @escaping @MainActor (Value) async -> Void
    ) -> Task<Void, Never> {
        let stream = Observations(read)
        return Task {
            var pending: Task<Void, Never>?
            var previousValue: Value?
            for await value in stream {
                if previousValue == value { continue }
                previousValue = value
                pending?.cancel()
                pending = Task {
                    await action(value)
                }
            }
            pending?.cancel()
        }
    }

    private static func publishEventNoteDigests(from library: NotesLibrary, events store: CalendarStore) async {
        let interval = DateInterval(
            start: .now,
            duration: Double(EventNoteDigest.lookAheadDays) * 86_400
        )
        let events = await store.backgroundEvents(in: interval)
        guard !Task.isCancelled else { return }
        if await EventNoteDigestPublisher().publish(events: events, library: library) {
            WidgetCenter.shared.reloadTimelines(ofKind: "EventNotesWidget")
        }
    }

    nonisolated private struct DigestTrigger: Equatable, Sendable {
        let revision: Int
        let notes: LinkedNoteIndex
    }

    nonisolated private struct RecapTrigger: Equatable, Sendable {
        let revision: Int
        let workdays: Set<Int>
    }
}
