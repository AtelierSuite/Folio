import Foundation

/// The recap prompt's identifiers. They sit outside `NotificationIdentifier.prefix`, so the calendar
/// alert replan leaves them alone.
public enum RecapNotification {
    public static let categoryIdentifier = "folio.recap"
    public static let openActionIdentifier = "folio.action.recap.open"
    public static let laterActionIdentifier = "folio.action.recap.later"
    public static let laterDelay: TimeInterval = 3600
    static let identifierPrefix = "folio.recap."
    static let timedPrefix = identifierPrefix + "time."
    static let arrivalPrefix = identifierPrefix + "home."
    static let laterPrefix = identifierPrefix + "later."
    static let dayUserInfoKey = "folio.recap.day"

    static func timedIdentifier(for dayKey: String) -> String {
        timedPrefix + dayKey
    }

    static func arrivalIdentifier(for dayKey: String) -> String {
        arrivalPrefix + dayKey
    }

    static func laterIdentifier(for dayKey: String) -> String {
        laterPrefix + dayKey
    }

    static func identifiers(for dayKey: String) -> [String] {
        [timedIdentifier(for: dayKey), arrivalIdentifier(for: dayKey), laterIdentifier(for: dayKey)]
    }

    public static func userInfo(forDayKey dayKey: String) -> [String: String] {
        [dayUserInfoKey: dayKey]
    }

    public static func dayKey(from userInfo: [AnyHashable: Any]) -> String? {
        userInfo[dayUserInfoKey] as? String
    }
}
