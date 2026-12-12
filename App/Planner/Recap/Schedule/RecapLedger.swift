import Foundation

/// Remembers the days a recap was sent on arrival or reviewed, so each day prompts at most once.
public struct RecapLedger: @unchecked Sendable {
    static let notifiedDayKey = "Recap.NotifiedDay"
    static let reviewedDayKey = "Recap.ReviewedDay"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = AppGroup.userDefaults) {
        self.defaults = defaults
    }

    public func hasNotified(on dayKey: String) -> Bool {
        defaults.string(forKey: Self.notifiedDayKey) == dayKey
    }

    public func recordNotified(on dayKey: String) {
        defaults.set(dayKey, forKey: Self.notifiedDayKey)
    }

    public func hasReviewed(on dayKey: String) -> Bool {
        defaults.string(forKey: Self.reviewedDayKey) == dayKey
    }

    /// Keeps the latest day, so reviewing an earlier day doesn't undo today's review. Day keys sort by date.
    public func recordReviewed(on dayKey: String) {
        guard dayKey > (defaults.string(forKey: Self.reviewedDayKey) ?? "") else { return }
        defaults.set(dayKey, forKey: Self.reviewedDayKey)
    }

    func isSettled(on dayKey: String) -> Bool {
        hasNotified(on: dayKey) || hasReviewed(on: dayKey)
    }
}
