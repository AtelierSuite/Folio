import Planner
import SwiftUI

extension NotificationAlertStyle {
    var title: String {
        switch self {
        case .standard, .timeSensitive: String(localized: "Style.Standard", table: "NotificationStyles")
        case .interactive: String(localized: "Style.Interactive", table: "NotificationStyles")
        case .alarm: String(localized: "Style.Alarm", table: "NotificationStyles")
        }
    }

    var systemImage: String {
        switch self {
        case .standard, .timeSensitive: "bell"
        case .interactive: "checklist"
        case .alarm: "alarm"
        }
    }
}
