import Foundation

public struct NotificationReplanReport: Sendable, Equatable {
    public let scheduledCount: Int
    public let pendingCount: Int
    public let alarmCount: Int
    public let nextFireDate: Date?
}
