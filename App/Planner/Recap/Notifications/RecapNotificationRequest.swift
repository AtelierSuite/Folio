import Foundation

public struct RecapNotificationRequest: Sendable, Hashable {
    public enum Trigger: Sendable, Hashable {
        case date(Date)
        case delay(TimeInterval)
    }

    public let identifier: String
    public let title: String
    public let body: String
    public let dayKey: String
    public let trigger: Trigger

    public init(identifier: String, title: String, body: String, dayKey: String, trigger: Trigger) {
        self.identifier = identifier
        self.title = title
        self.body = body
        self.dayKey = dayKey
        self.trigger = trigger
    }
}
