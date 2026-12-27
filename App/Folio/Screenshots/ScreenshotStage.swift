#if DEBUG
import Foundation

enum ScreenshotStage: String {
    case week
    case lists
    case notes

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
        case .week: .calendar
        case .lists: .lists
        case .notes: .notes
        }
    }
}
#endif
