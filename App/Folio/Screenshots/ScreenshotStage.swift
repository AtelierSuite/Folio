#if DEBUG
import Foundation

enum ScreenshotStage: String {
    case week
    case lists
    case notes
    case day
    case month
    case event
    case reminders
    case notebook

    static var requested: ScreenshotStage? {
        #if ATELIER_SCREENSHOTS && (targetEnvironment(simulator) || os(macOS))
        UserDefaults.standard.string(forKey: "FolioScreenshotStage").flatMap(ScreenshotStage.init(rawValue:))
        #else
        nil
        #endif
    }

    static var isActive: Bool { requested != nil }

    var tab: AppTab {
        switch self {
        case .week, .day, .month, .event: .calendar
        case .lists, .reminders: .lists
        case .notes, .notebook: .notes
        }
    }
}
#endif
