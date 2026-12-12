import Foundation

enum SchedulingPollPrototype {
    static let launchArgument = "-FolioSchedulingPollPrototype"

    static var isEnabled: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains(launchArgument)
        #else
        false
        #endif
    }
}
