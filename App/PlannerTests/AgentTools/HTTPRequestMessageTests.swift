import Foundation
import Testing
@testable import Planner

struct HTTPRequestMessageTests {
    private let post = "POST /mcp?session=1 HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Length: 4\r\n\r\n"

    @Test func waitsForTheWholeBody() throws {
        #expect(HTTPRequestMessage.parse(Data("POST /mcp HT".utf8)) == .incomplete)
        #expect(HTTPRequestMessage.parse(Data("\(post)ab".utf8)) == .incomplete)
        guard case .complete(let message) = HTTPRequestMessage.parse(Data("\(post)abcdef".utf8)) else {
            Issue.record("Expected a request")
            return
        }
        #expect(message.method == "POST")
        #expect(message.path == "/mcp")
        #expect(message.headers["host"] == "127.0.0.1")
        #expect(message.body == Data("abcd".utf8))
    }

    @Test func joinsChunks() {
        let head = "POST /mcp HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n"

        #expect(HTTPRequestMessage.parse(Data("\(head)3\r\nabc\r\n2;x=y\r\nde".utf8)) == .incomplete)
        #expect(HTTPRequestMessage.parse(Data("\(head)3\r\nabc\r\n0\r\n".utf8)) == .incomplete)
        guard case .complete(let message) = HTTPRequestMessage.parse(
            Data("\(head)3\r\nabc\r\n2;x=y\r\nde\r\n0\r\n\r\n".utf8)
        ) else {
            Issue.record("Expected a request")
            return
        }
        #expect(message.body == Data("abcde".utf8))
    }

    @Test(arguments: [
        "nonsense\r\n\r\n",
        "POST /mcp HTTP/1.1\r\nContent-Length: -4\r\n\r\n",
        "POST /mcp HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\nzz\r\n",
        "POST /mcp HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n1\r\nabc"
    ])
    func rejectsMalformedRequests(text: String) {
        #expect(HTTPRequestMessage.parse(Data(text.utf8)) == .malformed)
    }

    @Test func limitsSizes() {
        let hugeHeader = Data(repeating: 65, count: HTTPRequestMessage.largestHeader + 1)
        #expect(HTTPRequestMessage.parse(hugeHeader) == .tooLarge)
        for size in ["Content-Length: 999999999", "Content-Length: 9223372036854775807"] {
            #expect(HTTPRequestMessage.parse(Data("POST / HTTP/1.1\r\n\(size)\r\n\r\n".utf8)) == .tooLarge)
        }
        let chunk = "POST / HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n7fffffffffffffff\r\n"
        #expect(HTTPRequestMessage.parse(Data(chunk.utf8)) == .tooLarge)
    }
}
