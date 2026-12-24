import Foundation

enum HTTPBodyParseResult {
    case incomplete
    case malformed
    case tooLarge
    case complete(Data)

    static func fixedLength(_ received: Data, length: String?) -> HTTPBodyParseResult {
        guard let length else { return .complete(Data()) }
        guard let count = Int(length), count >= 0 else { return .malformed }
        guard count <= HTTPRequestMessage.largestBody else { return .tooLarge }
        return received.count >= count ? .complete(Data(received.prefix(count))) : .incomplete
    }

    static func chunked(_ received: Data) -> HTTPBodyParseResult {
        let lineBreak = Data("\r\n".utf8)
        var body = Data()
        var position = received.startIndex
        while let lineEnd = received.range(of: lineBreak, in: position..<received.endIndex) {
            let sizeText = String(data: received[position..<lineEnd.lowerBound], encoding: .ascii)?
                .prefix { $0 != ";" }
                .trimmingCharacters(in: .whitespaces)
            guard let sizeText, let size = Int(sizeText, radix: 16), size >= 0 else { return .malformed }
            guard size <= HTTPRequestMessage.largestBody - body.count else { return .tooLarge }
            if size == 0 {
                return endsTrailers(received[lineEnd.lowerBound...]) ? .complete(body) : .incomplete
            }
            let chunkEnd = lineEnd.upperBound + size
            guard received.endIndex >= chunkEnd + lineBreak.count else { return .incomplete }
            guard received[chunkEnd..<chunkEnd + lineBreak.count] == lineBreak else { return .malformed }
            body.append(received[lineEnd.upperBound..<chunkEnd])
            position = chunkEnd + lineBreak.count
        }
        return .incomplete
    }

    private static func endsTrailers(_ data: Data) -> Bool {
        data.range(of: Data("\r\n\r\n".utf8)) != nil
    }
}
