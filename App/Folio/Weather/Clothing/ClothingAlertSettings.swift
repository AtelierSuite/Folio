import Foundation

enum ClothingAlertSettings {
    static let isEnabledKey = "Weather.ClothingAlert.Enabled"
    static let minutesKey = "Weather.ClothingAlert.Minutes"
    static let defaultMinutes = 7 * 60

    static var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: isEnabledKey)
    }

    static var minutesAfterMidnight: Int {
        let defaults = UserDefaults.standard
        return defaults.object(forKey: minutesKey) == nil ? defaultMinutes : defaults.integer(forKey: minutesKey)
    }
}
