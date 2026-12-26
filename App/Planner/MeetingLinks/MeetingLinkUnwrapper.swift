import Foundation

/// Mail security gateways and redirectors wrap links in invitations; the meeting link is the wrapped one.
enum MeetingLinkUnwrapper {
    private static let maximumDepth = 3

    static func unwrap(_ url: URL) -> URL {
        var current = url
        for _ in 0..<maximumDepth {
            guard let inner = wrappedURL(in: current) else { break }
            current = inner
        }
        return current
    }

    private static func wrappedURL(in url: URL) -> URL? {
        guard let host = url.host(percentEncoded: false)?.lowercased() else { return nil }
        if host.hasSuffix("safelinks.protection.outlook.com") || host.hasSuffix("safelinks.protection.office365.us") {
            return queryURL(named: "url", in: url)
        }
        if host == "www.google.com" || host == "google.com", url.path() == "/url" {
            return queryURL(named: "q", in: url) ?? queryURL(named: "url", in: url)
        }
        if host == "urldefense.com" {
            return proofpointURL(in: url)
        }
        return nil
    }

    private static func queryURL(named name: String, in url: URL) -> URL? {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard let value = items.first(where: { $0.name.lowercased() == name })?.value else { return nil }
        return webURL(from: value)
    }

    /// `https://urldefense.com/v3/__<link>__;<replaced characters>!!<checksum>`
    private static func proofpointURL(in url: URL) -> URL? {
        let text = url.absoluteString
        guard let start = text.range(of: "/v3/__"),
              let end = text.range(of: "__;", range: start.upperBound..<text.endIndex) else { return nil }
        let encodedCharacters = String(text[end.upperBound...].prefix { $0 != "!" })
        return restored(String(text[start.upperBound..<end.lowerBound]), from: encodedCharacters).flatMap(webURL)
    }

    /// `*` stands for the next replaced character, and `**` with a length letter for a run of them.
    private static func restored(_ link: String, from encodedCharacters: String) -> String? {
        guard link.contains("*") else { return link }
        let base64 = encodedCharacters.replacing("-", with: "+").replacing("_", with: "/")
        let padding = String(repeating: "=", count: (4 - base64.count % 4) % 4)
        guard let data = Data(base64Encoded: base64 + padding),
              var replacements = String(data: data, encoding: .utf8).map({ Array($0)[...] }) else { return nil }
        var characters = Array(link)[...]
        var result = ""
        while let character = characters.popFirst() {
            guard character == "*" else {
                result.append(character)
                continue
            }
            var count = 1
            if characters.first == "*", let length = characters.dropFirst().first,
               let index = runLengthLetters.firstIndex(of: length) {
                count = index + 2
                characters = characters.dropFirst(2)
            }
            guard replacements.count >= count else { return nil }
            result += String(replacements.prefix(count))
            replacements = replacements.dropFirst(count)
        }
        return result
    }

    private static let runLengthLetters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_")

    private static func webURL(from text: String) -> URL? {
        guard let url = URL(string: text), let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" || MeetingLinkRule.customSchemes[scheme] != nil else { return nil }
        return url
    }
}
