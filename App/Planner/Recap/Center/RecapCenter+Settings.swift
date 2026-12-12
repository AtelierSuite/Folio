import Foundation

extension RecapCenter {
    public func setEnabled(_ isEnabled: Bool) async {
        self.isEnabled = isEnabled
        settings.isEnabled = isEnabled
        if isEnabled && trigger == .arrival {
            homeMonitor?.requestAuthorization()
        }
        await reschedule()
    }

    public func setTrigger(_ trigger: RecapTrigger) async {
        guard isArrivalSupported || trigger == .time else { return }
        self.trigger = trigger
        settings.trigger = trigger
        if trigger == .arrival {
            homeMonitor?.requestAuthorization()
        }
        await reschedule()
    }

    public func setMinutes(_ minutes: Int) async {
        self.minutes = minutes
        settings.minutes = minutes
        await reschedule()
    }

    public func setEarliestMinutes(_ minutes: Int) async {
        earliestMinutes = minutes
        settings.earliestMinutes = minutes
        await reschedule()
    }

    public func setDays(_ days: RecapDays) async {
        self.days = days
        settings.days = days
        await reschedule()
    }

    public func setPlace(_ place: RecapPlace?) async {
        self.place = place
        settings.place = place
        await reschedule()
    }

    public func refreshAuthorization() {
        authorization = homeMonitor?.authorization ?? .notDetermined
    }

    /// Picks up settings that changed on another device through iCloud.
    public func reloadSettings() async {
        isEnabled = settings.isEnabled
        trigger = isArrivalSupported ? settings.trigger : .time
        minutes = settings.minutes
        earliestMinutes = settings.earliestMinutes
        days = settings.days
        place = settings.place
        await reschedule()
    }
}
