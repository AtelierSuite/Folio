import Foundation

public struct HTTPRequestMessage: Sendable, Equatable {
    public struct Header: Sendable, Equatable {
        public let name: String
        public let value: String
    }

    public let method: String
    public let path: String
    public let version: String
    public let headers: [Header]
    public internal(set) var body = Data()

    func values(for name: String) -> [String] {
        headers.filter { $0.name.caseInsensitiveCompare(name) == .orderedSame }.map(\.value)
    }
}
