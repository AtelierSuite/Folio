import Foundation
import UserNotifications

public struct UserNotificationCenterClient: NotificationCenterClient {
    let attachmentFactory: NotificationAttachmentFactory?

    public init(capabilities: PlatformCapabilities) {
        attachmentFactory = capabilities.supports(.notificationThumbnails) ? NotificationAttachmentFactory() : nil
    }

    private var center: UNUserNotificationCenter {
        .current()
    }

    public func authorization() async -> NotificationAuthorization {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: .notDetermined
        case .authorized, .provisional, .ephemeral: .authorized
        case .denied: .denied
        @unknown default: .denied
        }
    }

    public func requestAuthorization() async throws -> Bool {
        try await center.requestAuthorization(options: [.alert, .sound, .badge])
    }

    public func pendingIdentifiers() async -> [String] {
        await center.pendingNotificationRequests().map(\.identifier)
    }

    @concurrent
    public func add(_ notification: PlannedNotification) async throws {
        let interval = notification.triggerInterval(from: .now)
        let request = UNNotificationRequest(
            identifier: notification.id,
            content: UNNotificationContent.make(
                notification, attachments: attachmentFactory?.attachments(for: notification) ?? []
            ),
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        )
        try await center.add(request)
    }

    public func removePending(withIdentifiers identifiers: [String]) async {
        guard !identifiers.isEmpty else { return }
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    public func deliveredEndDates() async -> [String: Date] {
        var endDates: [String: Date] = [:]
        for notification in await center.deliveredNotifications() {
            let request = notification.request
            if let endDate = NotificationUserInfo.endDate(from: request.content.userInfo) {
                endDates[request.identifier] = endDate
            }
        }
        return endDates
    }

    public func deliveredReminderReferences() async -> [String: CalendarItemReference] {
        reminderReferences(in: await center.deliveredNotifications().map(\.request))
    }

    public func snoozedReminderReferences() async -> [String: CalendarItemReference] {
        let pending = await center.pendingNotificationRequests()
        return reminderReferences(in: pending.filter { NotificationSnooze.isSnooze($0.identifier) })
    }

    private func reminderReferences(in requests: [UNNotificationRequest]) -> [String: CalendarItemReference] {
        var references: [String: CalendarItemReference] = [:]
        for request in requests {
            let userInfo = request.content.userInfo
            if NotificationUserInfo.kind(from: userInfo) == .reminder,
               let reference = NotificationUserInfo.reference(from: userInfo) {
                references[request.identifier] = reference
            }
        }
        return references
    }

    public func removeDelivered(withIdentifiers identifiers: [String]) async {
        guard !identifiers.isEmpty else { return }
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }
}
