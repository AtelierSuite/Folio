import Foundation

/// An HTTP/1.1 request read from a socket, parsed again from the start as more bytes arrive.
public struct HTTPRequestMessage: Sendable, Equatable {
    public enum ParseResult: Sendable, Equatable {
        case incomplete
        case malformed
        case tooLarge
        case complete(HTTPRequestMessage)
    }

    public static let largestHeader = 64 * 1024
    public static let largestBody = 4 * 1024 * 1024

    public let method: String
    public let path: String
    public let headers: [String: String]
    public let body: Data

    public static func parse(_ data: Data) -> ParseResult {
        guard let headerEnd = data.range(of: Data("\r\n\r\n".utf8)) else {
            return data.count > largestHeader ? .tooLarge : .incomplete
        }
        guard headerEnd.lowerBound - data.startIndex <= largestHeader else { return .tooLarge }
        guard let head = String(data: data[..<headerEnd.lowerBound], encoding: .utf8) else { return .malformed }
        let lines = head.components(separatedBy: "\r\n")
        let requestLine = lines[0].split(separator: " ")
        guard requestLine.count == 3, requestLine[2].hasPrefix("HTTP/1.") else { return .malformed }

        guard let headers = headers(in: lines.dropFirst()) else { return .malformed }
        let received = data[headerEnd.upperBound...]
        let body: HTTPBodyParseResult = if let encoding = headers["transfer-encoding"] {
            encoding.lowercased() == "chunked" ? .chunked(received) : .malformed
        } else {
            .fixedLength(received, length: headers["content-length"])
        }
        switch body {
        case .incomplete: return .incomplete
        case .malformed: return .malformed
        case .tooLarge: return .tooLarge
        case .complete(let body):
            return .complete(HTTPRequestMessage(
                method: String(requestLine[0]),
                path: String(requestLine[1].prefix { $0 != "?" }),
                headers: headers,
                body: body
            ))
        }
    }

    private static func headers(in lines: ArraySlice<String>) -> [String: String]? {
        var headers: [String: String] = [:]
        for line in lines {
            guard let colon = line.firstIndex(of: ":") else { return nil }
            headers[line[..<colon].lowercased()] = line[line.index(after: colon)...]
                .trimmingCharacters(in: .whitespaces)
        }
        return headers
    }
}
