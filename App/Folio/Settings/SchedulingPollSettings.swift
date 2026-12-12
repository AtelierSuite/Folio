import Foundation

enum SchedulingPollSettings {
    static let isEnabledKey = "Calendar.SchedulingPoll.IsEnabled"

    static var defaultIsEnabled: Bool {
        Locale.current.region == .japan
    }
}
