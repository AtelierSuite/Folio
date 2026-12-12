import Foundation

extension CalendarStore {
    static let storeChangeDebounce: Duration = .milliseconds(300)
    static let ownChangeNoticeWindow: Duration = .seconds(1)

    /// EventKit posts a store change for Folio's own writes too, after they've already been reloaded,
    /// so the first notice within a second of a write is skipped.
    func reloadAfterOwnChange() async {
        ownChangeNoticeDeadline = .now + Self.ownChangeNoticeWindow
        await handleExternalChange()
    }

    /// Reminder writes leave calendars and events untouched, so only reminders are fetched again.
    /// On a device the fetch right after a save can still return the old reminder, so its notice isn't skipped.
    func reloadAfterOwnReminderChange() async {
        ownReminderChangeNoticeDeadline = .now + Self.ownChangeNoticeWindow
        await reloadReminders()
    }

    private func reloadReminders() async {
        await repository.reloadReminders(visible: visibleInterval)
        eventKitRevision += 1
        contentRevision += 1
    }

    /// Notices that arrive while a reload is waiting share it, so a burst of iCloud changes costs one reload.
    func noteStoreChange() {
        if let deadline = ownChangeNoticeDeadline {
            ownChangeNoticeDeadline = nil
            if ContinuousClock.now < deadline { return }
        }
        let followsOwnReminderChange = ownReminderChangeNoticeDeadline.map { ContinuousClock.now < $0 } ?? false
        ownReminderChangeNoticeDeadline = nil
        if !followsOwnReminderChange {
            storeChangeReloadsEverything = true
        }
        guard storeChangeReload == nil else { return }
        storeChangeReload = Task { [weak self] in
            try? await Task.sleep(for: Self.storeChangeDebounce)
            guard let self, !Task.isCancelled else { return }
            storeChangeReload = nil
            let reloadsEverything = storeChangeReloadsEverything
            storeChangeReloadsEverything = false
            if reloadsEverything {
                await handleExternalChange()
            } else {
                await reloadReminders()
            }
        }
    }
}
