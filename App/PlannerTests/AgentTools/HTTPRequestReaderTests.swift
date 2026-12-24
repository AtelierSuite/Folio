import Foundation
import Testing
@testable import Planner

struct HTTPRequestReaderTests {
    private static let host = "Host: 127.0.0.1\r\n"
    private static let chunked = "POST /mcp HTTP/1.1\r\n\(host)Transfer-Encoding: chunked\r\n\r\n"

    private func read(_ text: String) throws -> HTTPRequestMessage? {
        var reader = HTTPRequestReader()
        return try reader.append(Data(text.utf8))
    }

    @Test func readsABodyOfKnownLength() throws {
        let head = "POST /mcp?session=1 HTTP/1.1\r\nhOsT: 127.0.0.1\r\ncontent-length: 4\r\n\r\n"

        #expect(try read("\(head)abc") == nil)
        let message = try #require(try read("\(head)abcdef"))
        #expect(message.method == "POST")
        #expect(message.path == "/mcp")
        #expect(message.values(for: "HOST") == ["127.0.0.1"])
        #expect(message.body == Data("abcd".utf8))
    }

    @Test func joinsPiecesOfAnySize() throws {
        let text = "\(Self.chunked)3\r\nabc\r\n2;x=y\r\nde\r\n0\r\nChecksum: 1\r\n\r\n"

        for size in 1...text.utf8.count {
            var reader = HTTPRequestReader()
            var message: HTTPRequestMessage?
            let bytes = Array(text.utf8)
            for start in stride(from: 0, to: bytes.count, by: size) {
                #expect(message == nil)
                message = try reader.append(Data(bytes[start..<min(start + size, bytes.count)]))
            }
            #expect(message?.body == Data("abcde".utf8))
        }
    }

    @Test(arguments: ["0\r\n", "0\r\n\r", "0\r\nChecksum: 1\r\n", "3\r\nabc\r\n0"])
    func waitsForTheWholeChunkedEnding(body: String) throws {
        #expect(try read(Self.chunked + body) == nil)
    }

    @Test(arguments: [
        "nonsense\r\n\r\n",
        "POST /mcp HTTP/2\r\n\(host)\r\n",
        "POST /mcp HTTP/1.1\r\n\r\n",
        "POST /mcp HTTP/1.1\r\n\(host)\(host)\r\n",
        "POST /mcp HTTP/1.1\r\n\(host)Content-Length: -4\r\n\r\n",
        "POST /mcp HTTP/1.1\r\n\(host)Content-Length: 4\r\ncontent-length: 4\r\n\r\nabcd",
        "POST /mcp HTTP/1.1\r\n\(host)Content-Length: 4, 4\r\n\r\nabcd",
        "POST /mcp HTTP/1.1\r\n\(host)Content-Length: 4\r\nTransfer-Encoding: chunked\r\n\r\n0\r\n\r\n",
        "POST /mcp HTTP/1.1\r\n\(host)Transfer-Encoding: gzip\r\n\r\n",
        "POST /mcp HTTP/1.1\r\n\(host)Content-Length : 4\r\n\r\nabcd",
        "POST /mcp HTTP/1.1\r\n\(host) folded: 1\r\n\r\n",
        "POST /mcp HTTP/1.1\r\n\(host)Note: a\nHost: b\r\n\r\n",
        "\(chunked)zz\r\n",
        "\(chunked)-1\r\n",
        "\(chunked)\r\n",
        "\(chunked)1\r\nabc\r\n"
    ])
    func refusesMalformedRequests(text: String) {
        #expect(throws: HTTPRequestError.malformed) { try read(text) }
    }

    @Test(arguments: [
        "POST / HTTP/1.1\r\n\(host)Content-Length: 999999999\r\n\r\n",
        "POST / HTTP/1.1\r\n\(host)Content-Length: 99999999999999999999999\r\n\r\n",
        "\(chunked)7fffffffffffffff\r\n",
        "\(chunked)ffffffffffffffffffffffff\r\n",
        String(repeating: "A", count: HTTPRequestReader.largestHead + 100)
    ])
    func refusesRequestsThatAreTooLarge(text: String) {
        #expect(throws: HTTPRequestError.tooLarge) { try read(text) }
    }

    @Test func limitsAllChunksTogether() throws {
        var reader = HTTPRequestReader()
        _ = try reader.append(Data(Self.chunked.utf8))
        let chunk = Data("100000\r\n".utf8) + Data(count: 0x100000) + Data("\r\n".utf8)
        for _ in 0..<4 {
            #expect(try reader.append(chunk) == nil)
        }
        #expect(throws: HTTPRequestError.tooLarge) { try reader.append(Data("1\r\n".utf8)) }
    }
}
