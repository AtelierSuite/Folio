import Foundation
import UserNotifications

extension UNNotificationContent {
    func keptCopy() -> UNNotificationContent {
        guard let copy = mutableCopy() as? UNMutableNotificationContent else { return self }
        if !NotificationUserInfo.isKept(userInfo) {
            copy.userInfo[NotificationUserInfo.keptInterruptionLevelKey] = interruptionLevel.rawValue
        }
        copy.interruptionLevel = .passive
        copy.sound = nil
        return copy
    }

    /// Kept copies and banner-only alerts are silent, so snoozing one has to bring back the original sound and level.
    func restoredForSnooze() -> UNNotificationContent {
        let level = NotificationUserInfo.keptInterruptionLevel(from: userInfo)
        guard level != nil || NotificationUserInfo.isBannerOnly(userInfo),
              let copy = mutableCopy() as? UNMutableNotificationContent else { return self }
        copy.userInfo[NotificationUserInfo.keptInterruptionLevelKey] = nil
        copy.userInfo[NotificationUserInfo.bannerOnlyKey] = nil
        copy.interruptionLevel = level ?? interruptionLevel
        copy.sound = Self.sound(for: NotificationUserInfo.sound(from: userInfo) ?? .system)
        return copy
    }
}
