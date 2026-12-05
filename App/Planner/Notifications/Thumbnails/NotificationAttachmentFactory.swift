import Foundation
import UniformTypeIdentifiers
import UserNotifications

/// The system moves an attachment's file into its own store, so every alert gets a fresh copy.
struct NotificationAttachmentFactory: Sendable {
    static let thumbnailIdentifier = "folio.thumbnail"

    let directory: URL

    init(directory: URL = FileManager.default.temporaryDirectory.appending(path: "NotificationAttachments")) {
        self.directory = directory
    }

    func attachments(for notification: PlannedNotification) -> [UNNotificationAttachment] {
        let color = notification.content.color ?? notification.color
        let picture = notification.imageURL.flatMap(NotificationThumbnailImage.jpegData(from:))
            .map { (data: $0, type: UTType.jpeg) }
            ?? artwork(for: notification, color: color).map { (data: $0, type: UTType.png) }
        guard let picture else { return [] }
        return attachment(data: picture.data, type: picture.type).map { [$0] } ?? []
    }

    func medicationAttachments() -> [UNNotificationAttachment] {
        #if canImport(UIKit) && !os(watchOS)
        guard let data = NotificationThumbnailArtwork.medicationPNGData() else { return [] }
        return attachment(data: data, type: .png).map { [$0] } ?? []
        #else
        []
        #endif
    }

    private func attachment(data: Data, type: UTType) -> UNNotificationAttachment? {
        guard let fileExtension = type.preferredFilenameExtension else { return nil }
        let url = directory.appending(path: "\(UUID().uuidString).\(fileExtension)")
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: url)
            return try UNNotificationAttachment(
                identifier: Self.thumbnailIdentifier,
                url: url,
                options: [UNNotificationAttachmentOptionsTypeHintKey: type.identifier]
            )
        } catch {
            try? FileManager.default.removeItem(at: url)
            return nil
        }
    }

    private func artwork(for notification: PlannedNotification, color: PlannerColor?) -> Data? {
        #if canImport(UIKit) && !os(watchOS)
        if notification.isBirthday {
            return NotificationBirthdayArtwork.pngData()
        }
        return NotificationThumbnailArtwork.pngData(for: notification.kind, color: color)
        #else
        nil
        #endif
    }
}
