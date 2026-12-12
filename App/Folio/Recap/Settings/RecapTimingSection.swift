import Planner
import SwiftUI

struct RecapTimingSection: View {
    @Environment(RecapCenter.self) private var recap
    @Environment(PermissionCenter.self) private var permissions

    var body: some View {
        Section {
            if recap.isArrivalSupported {
                Picker(String(localized: "Settings.Trigger", table: "Recap"), selection: Binding(
                    get: { recap.trigger },
                    set: { trigger in Task { await choose(trigger) } }
                )) {
                    Text(String(localized: "Trigger.Time", table: "Recap")).tag(RecapTrigger.time)
                    Text(String(localized: "Trigger.Arrival", table: "Recap")).tag(RecapTrigger.arrival)
                }
                .accessibilityIdentifier("RecapTrigger")
            }
            if recap.trigger == .arrival {
                RecapHomePicker()
                MinutesOfDayPicker(
                    title: String(localized: "Settings.Earliest", table: "Recap"),
                    minutes: recap.earliestMinutes
                ) { minutes in Task { await recap.setEarliestMinutes(minutes) } }
                .accessibilityIdentifier("RecapEarliestTime")
            }
            MinutesOfDayPicker(
                title: recap.trigger == .arrival
                    ? String(localized: "Settings.Latest", table: "Recap")
                    : String(localized: "Settings.Time", table: "Recap"),
                minutes: recap.minutes
            ) { minutes in Task { await recap.setMinutes(minutes) } }
            .accessibilityIdentifier("RecapTime")
        } footer: {
            if recap.trigger == .arrival {
                Text(arrivalFooter)
            }
        }
    }

    private var arrivalFooter: String {
        if recap.place == nil {
            String(localized: "Settings.HomeNeeded", table: "Recap")
        } else if recap.earliestMinutes >= recap.minutes {
            String(localized: "Settings.WindowEmpty", table: "Recap")
        } else if recap.authorization == .denied || permissions.isBlocked(.location) {
            String(localized: "Settings.LocationDenied", table: "Recap")
        } else {
            String(localized: "Settings.ArrivalFooter", table: "Recap")
        }
    }

    private func choose(_ trigger: RecapTrigger) async {
        if trigger == .arrival {
            guard await permissions.allowsTurningOn(true, needing: .location) else { return }
        }
        await recap.setTrigger(trigger)
    }
}
