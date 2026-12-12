import Foundation

public struct PollLink: Sendable, Hashable, Codable, Identifiable {
    public let id: String
    public let key: String

    public init(id: String, key: String) {
        self.id = id
        self.key = key
    }
}

public enum PollDeepLink {
    static let scheme = "folio"

    public static func url(id: String, key: String) -> URL {
        var components = URLComponents()
        components.scheme = scheme
        components.host = "poll"
        components.path = "/\(id)"
        components.fragment = key
        return components.url ?? URL(string: "\(scheme)://poll/\(id)#\(key)")!
    }

    public static func url(for link: PollLink) -> URL {
        url(id: link.id, key: link.key)
    }

    public static func webURL(baseURL: URL, link: PollLink) -> URL {
        var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) ?? URLComponents()
        let trimmedPath = components.path.hasSuffix("/") ? String(components.path.dropLast()) : components.path
        components.path = "\(trimmedPath)/p/\(link.id)"
        components.fragment = link.key
        return components.url ?? baseURL
    }

    public static func parse(_ url: URL) -> PollLink? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let fragment = components.fragment, !fragment.isEmpty else {
            return nil
        }

        let schemeLower = components.scheme?.lowercased()
        if schemeLower == scheme, components.host?.lowercased() == "poll" {
            let pollId = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            guard !pollId.isEmpty else { return nil }
            return PollLink(id: pollId, key: fragment)
        }

        if schemeLower == "https" || schemeLower == "http" {
            let parts = components.path.split(separator: "/").map(String.init)
            if parts.count == 2, parts[0] == "p", !parts[1].isEmpty {
                return PollLink(id: parts[1], key: fragment)
            }
        }

        return nil
    }
}
