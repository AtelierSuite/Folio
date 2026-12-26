#if canImport(AlarmKit) && os(iOS)
import AlarmKit
import Foundation

public struct FolioAlarmMetadata: AlarmMetadata {
    public let title: String?
    public let link: URL?

    public init(_ request: AlarmRequest) {
        title = request.title
        link = request.link
    }
}
#endif
