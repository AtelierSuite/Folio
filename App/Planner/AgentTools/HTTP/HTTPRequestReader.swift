import Foundation

/// Puts one HTTP/1.1 request together from the pieces it arrives in, going over each byte once.
public struct HTTPRequestReader: Sendable {
    public static let largestHead = 64 * 1024
    public static let largestBody = 4 * 1024 * 1024
    private static let largestLine = 4 * 1024
    private static let lineBreak = Data("\r\n".utf8)

    private enum Part {
        case head
        case body(remaining: Int)
        case chunkSize
        case chunk(remaining: Int)
        case chunkEnd
        case trailers(size: Int)
        case complete
    }

    private var buffer = Data()
    private var position = 0
    private var searchedCount = 0
    private var part = Part.head
    private var message: HTTPRequestMessage?
    private var body = Data()

    public init() {}

    /// Returns the request once all of it has arrived.
    public mutating func append(_ data: Data) throws(HTTPRequestError) -> HTTPRequestMessage? {
        buffer.append(data)
        while try advance() {}
        discardReadBytes()
        guard case .complete = part else { return nil }
        message?.body = body
        return message
    }

    // swiftlint:disable cyclomatic_complexity
    /// Returns false when more bytes are needed.
    private mutating func advance() throws(HTTPRequestError) -> Bool {
        switch part {
        case .head:
            guard let head = try nextBytes(before: Data("\r\n\r\n".utf8), limit: Self.largestHead) else { return false }
            let message = try HTTPRequestMessage(head: head)
            self.message = message
            part = try Self.bodyPart(of: message)
        case .body(let remaining):
            part = try takeBody(remaining).map { .body(remaining: $0) } ?? .complete
            if case .body = part { return false }
        case .chunkSize:
            guard let line = try nextBytes(before: Self.lineBreak, limit: Self.largestLine) else { return false }
            let size = try Self.chunkSize(in: line)
            guard size <= Self.largestBody - body.count else { throw .tooLarge }
            part = size == 0 ? .trailers(size: 0) : .chunk(remaining: size)
        case .chunk(let remaining):
            part = try takeBody(remaining).map { .chunk(remaining: $0) } ?? .chunkEnd
            if case .chunk = part { return false }
        case .chunkEnd:
            guard buffer.count - position >= Self.lineBreak.count else { return false }
            guard buffer[position..<position + Self.lineBreak.count] == Self.lineBreak else { throw .malformed }
            position += Self.lineBreak.count
            searchedCount = position
            part = .chunkSize
        case .trailers(let size):
            guard let line = try nextBytes(before: Self.lineBreak, limit: Self.largestLine) else { return false }
            guard size + line.count <= Self.largestHead else { throw .tooLarge }
            part = line.isEmpty ? .complete : .trailers(size: size + line.count)
        case .complete:
            return false
        }
        return true
    }
    // swiftlint:enable cyclomatic_complexity

    private static func bodyPart(of message: HTTPRequestMessage) throws(HTTPRequestError) -> Part {
        let lengths = message.values(for: "Content-Length")
        let encodings = message.values(for: "Transfer-Encoding")
        guard encodings.isEmpty else {
            guard lengths.isEmpty, encodings.map({ $0.lowercased() }) == ["chunked"] else { throw .malformed }
            return .chunkSize
        }
        guard let length = lengths.first else { return .complete }
        guard lengths.count == 1, !length.isEmpty, length.utf8.allSatisfy({ (48...57).contains($0) }) else {
            throw .malformed
        }
        guard let count = Int(length), count <= largestBody else { throw .tooLarge }
        return count == 0 ? .complete : .body(remaining: count)
    }

    private static func chunkSize(in line: Data) throws(HTTPRequestError) -> Int {
        guard let text = String(data: line, encoding: .ascii) else { throw .malformed }
        let digits = text.prefix { $0 != ";" }.trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
        guard !digits.isEmpty, digits.allSatisfy(\.isHexDigit) else { throw .malformed }
        guard let size = Int(digits, radix: 16) else { throw .tooLarge }
        return size
    }

    /// Moves up to `count` bytes to the body and returns how many are still missing, or nil when none are.
    private mutating func takeBody(_ count: Int) throws(HTTPRequestError) -> Int? {
        let available = min(count, buffer.count - position)
        body.append(buffer[position..<position + available])
        position += available
        searchedCount = position
        return available == count ? nil : count - available
    }

    private mutating func nextBytes(before separator: Data, limit: Int) throws(HTTPRequestError) -> Data? {
        let searchStart = max(position, searchedCount - separator.count + 1)
        guard let found = buffer.range(of: separator, in: searchStart..<buffer.count) else {
            guard buffer.count - position <= limit + separator.count else { throw .tooLarge }
            searchedCount = buffer.count
            return nil
        }
        guard found.lowerBound - position <= limit else { throw .tooLarge }
        let bytes = Data(buffer[position..<found.lowerBound])
        position = found.upperBound
        searchedCount = position
        return bytes
    }

    private mutating func discardReadBytes() {
        guard position > 0 else { return }
        buffer = Data(buffer[position...])
        searchedCount -= position
        position = 0
    }
}
