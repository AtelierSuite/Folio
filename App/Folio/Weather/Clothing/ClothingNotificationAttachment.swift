import ImageIO
import Planner
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

enum ClothingNotificationAttachment {
    private static let identifier = "folio.wear.image"
    private static let side: CGFloat = 600
    private static let directory = FileManager.default.temporaryDirectory.appending(path: "ClothingAttachments")

    static func attachment(for level: ClothingLevel) -> UNNotificationAttachment? {
        guard let data = pngData(for: level) else { return nil }
        let url = directory.appending(path: "\(UUID().uuidString).png")
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: url)
            return try UNNotificationAttachment(
                identifier: identifier,
                url: url,
                options: [UNNotificationAttachmentOptionsTypeHintKey: UTType.png.identifier]
            )
        } catch {
            try? FileManager.default.removeItem(at: url)
            return nil
        }
    }

    private static func pngData(for level: ClothingLevel) -> Data? {
        let renderer = ImageRenderer(content: artwork(for: level))
        renderer.scale = 1
        renderer.isOpaque = true
        guard let image = renderer.cgImage else { return nil }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            output, UTType.png.identifier as CFString, 1, nil
        ) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? output as Data : nil
    }

    private static func artwork(for level: ClothingLevel) -> some View {
        Image(level.imageName)
            .resizable()
            .scaledToFit()
            .padding(side * 0.14)
            .frame(width: side, height: side)
            .background(
                LinearGradient(
                    colors: [Color(red: 0.89, green: 0.95, blue: 1), Color(red: 0.97, green: 0.98, blue: 1)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .environment(\.colorScheme, .light)
    }
}
