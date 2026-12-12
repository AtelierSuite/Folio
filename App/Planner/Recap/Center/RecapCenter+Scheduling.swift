import Foundation

extension RecapCenter {
    func performReschedule() async {
        let now = clock()
        let pending = await poster.pendingIdentifiers()
        guard isEnabled else {
            poster.removePending(pending)
            await homeMonitor?.monitor(nil)
            return
        }
        poster.removePending(pending.filter { $0.hasPrefix(RecapNotification.timedPrefix) })
        await homeMonitor?.monitor(isWatchingHome ? place?.coordinate : nil)
        for fireDate in plan.upcomingFireDates(after: now) {
            let dayKey = Self.dayKey(for: fireDate, in: calendar)
            guard !ledger.isSettled(on: dayKey) else { continue }
            let recap = await loader.day(fireDate)
            guard !recap.isQuiet else { continue }
            await poster.add(request(
                RecapNotification.timedIdentifier(for: dayKey), for: recap, dayKey: dayKey, trigger: .date(fireDate)
            ))
        }
    }

    /// Marks the day's recap as done, so no prompt for it goes out or stays in Notification Center.
    public func markReviewed(_ date: Date) {
        let dayKey = Self.dayKey(for: date, in: calendar)
        ledger.recordReviewed(on: dayKey)
        if dayKey > (reviewedDayKey ?? "") {
            reviewedDayKey = dayKey
        }
        let identifiers = RecapNotification.identifiers(for: dayKey)
        poster.removePending(identifiers)
        poster.removeDelivered(identifiers)
    }

    /// Sends the day's prompt again in an hour, for the Remind Me Later action.
    public func remindLater(dayKey: String) async {
        guard let date = DailyNoteNaming.date(forDayKey: dayKey, timeZone: calendar.timeZone) else { return }
        let recap = await loader.day(date)
        await poster.add(request(
            RecapNotification.laterIdentifier(for: dayKey),
            for: recap,
            dayKey: dayKey,
            trigger: .delay(RecapNotification.laterDelay)
        ))
    }

    func request(
        _ identifier: String,
        for recap: RecapDay,
        dayKey: String,
        trigger: RecapNotificationRequest.Trigger,
        isArrival: Bool = false
    ) -> RecapNotificationRequest {
        RecapNotificationRequest(
            identifier: identifier,
            title: RecapNotificationText.title(isArrival: isArrival),
            body: RecapNotificationText.body(for: recap),
            dayKey: dayKey,
            trigger: trigger
        )
    }
}
