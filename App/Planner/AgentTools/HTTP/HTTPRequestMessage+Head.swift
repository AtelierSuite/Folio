import Foundation

extension HTTPRequestMessage {
    private static let separators = Set("()<>@,;:\\\"/[]?={}".utf8)

    /// Reads the request line and headers, without the blank line that ends them.
    init(head: Data) throws(HTTPRequestError) {
        guard let text = String(data: head, encoding: .utf8) else { throw .malformed }
        let lines = text.components(separatedBy: "\r\n")
        let requestLine = lines[0].split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        guard requestLine.count == 3, Self.isToken(requestLine[0]), requestLine[1].hasPrefix("/"),
              ["HTTP/1.0", "HTTP/1.1"].contains(requestLine[2]) else {
            throw .malformed
        }
        method = requestLine[0]
        path = String(requestLine[1].prefix { $0 != "?" })
        version = requestLine[2]
        var headers: [Header] = []
        for line in lines.dropFirst() {
            headers.append(try Self.header(in: line))
        }
        self.headers = headers
        let hosts = values(for: "Host").count
        guard hosts == 1 || (hosts == 0 && version == "HTTP/1.0") else { throw .malformed }
    }

    private static func header(in line: String) throws(HTTPRequestError) -> Header {
        guard let colon = line.firstIndex(of: ":") else { throw .malformed }
        let name = String(line[..<colon])
        let value = line[line.index(after: colon)...].trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
        guard isToken(name), value.utf8.allSatisfy({ $0 == 9 || ($0 >= 32 && $0 != 127) }) else {
            throw .malformed
        }
        return Header(name: name, value: value)
    }

    private static func isToken(_ text: String) -> Bool {
        !text.isEmpty && text.utf8.allSatisfy { $0 > 32 && $0 < 127 && !separators.contains($0) }
    }
}
