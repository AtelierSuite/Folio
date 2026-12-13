import Foundation
import Planner

struct RemotePollOption: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let start: TimeInterval

    var startDate: Date { Date(timeIntervalSince1970: start) }
}

struct RemotePollPayload: Codable, Hashable, Sendable {
    let version: Int
    let title: String
    let location: String?
    let duration: TimeInterval
    let options: [RemotePollOption]
    var confirmedOptionId: String?

    enum CodingKeys: String, CodingKey {
        case version = "v"
        case title
        case location
        case duration
        case options
        case confirmedOptionId
    }
}

struct RemoteResponsePayload: Codable, Hashable, Sendable {
    let version: Int
    let name: String
    let answers: [String: String]

    enum CodingKeys: String, CodingKey {
        case version = "v"
        case name
        case answers
    }
}

struct RemotePollResponse: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let answers: [String: PollAnswer]
}

struct DecryptedRemotePoll: Hashable, Sendable {
    let link: PollLink
    let payload: RemotePollPayload
    let responses: [RemotePollResponse]
    let expiresAt: Date
}

enum PollWebClientError: LocalizedError {
    case notConfigured
    case expired
    case notFound
    case serverError(Int)

    var errorDescription: String? {
        switch self {
        case .notConfigured: "No poll server URL is configured."
        case .expired: "This poll has expired."
        case .notFound: "This poll could not be found."
        case let .serverError(code): "Server returned status \(code)."
        }
    }
}

enum PollWebClient {
    static let baseURLDefaultsKey = "SchedulingPoll.BaseURL"
    static let baseURLLaunchArgument = "-FolioPollBaseURL"
    static let defaultLocalBaseURL = URL(string: "http://127.0.0.1:8787")!

    static var baseURL: URL {
        let arguments = ProcessInfo.processInfo.arguments
        if let flagIndex = arguments.firstIndex(of: baseURLLaunchArgument),
           arguments.indices.contains(flagIndex + 1),
           let url = normalizedURL(from: arguments[flagIndex + 1]) {
            return url
        }
        if let stored = UserDefaults.standard.string(forKey: baseURLDefaultsKey),
           let url = normalizedURL(from: stored) {
            return url
        }
        if let infoValue = Bundle.main.object(forInfoDictionaryKey: "FolioPollBaseURL") as? String,
           let url = normalizedURL(from: infoValue) {
            return url
        }
        return defaultLocalBaseURL
    }

    private static func normalizedURL(from rawValue: String) -> URL? {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.hasPrefix("$(") else { return nil }
        if trimmed.contains("://") {
            return URL(string: trimmed)
        }
        return URL(string: "https://\(trimmed)")
    }

    static func createPoll(
        title: String,
        location: String?,
        duration: TimeInterval,
        startDates: [Date],
        expiryDaysAfterLast: Int = 7
    ) async throws -> (link: PollLink, hostToken: String) {
        let baseURL = Self.baseURL
        let key = PollCrypto.generateKey()
        let hostToken = PollCrypto.generateToken()
        let options = startDates.sorted().enumerated().map { index, date in
            RemotePollOption(id: "o\(index + 1)", start: date.timeIntervalSince1970.rounded())
        }
        let payload = RemotePollPayload(
            version: 1,
            title: title,
            location: location,
            duration: duration,
            options: options,
            confirmedOptionId: nil
        )
        let ciphertext = try PollCrypto.encrypt(payload, key: key)
        let lastEnd = (startDates.max() ?? .now).addingTimeInterval(duration)
        let expiresAt = Int(max(
            lastEnd.addingTimeInterval(TimeInterval(expiryDaysAfterLast * 86_400)).timeIntervalSince1970,
            Date.now.addingTimeInterval(86_400).timeIntervalSince1970
        ).rounded())

        var request = URLRequest(url: baseURL.appending(path: "api/polls"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(CreatePollRequest(
            ciphertext: ciphertext,
            hostToken: hostToken,
            expiresAt: expiresAt
        ))

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw PollWebClientError.serverError(0) }
        guard (200...299).contains(http.statusCode) else { throw PollWebClientError.serverError(http.statusCode) }
        let created = try JSONDecoder().decode(CreatePollResponse.self, from: data)
        return (PollLink(id: created.id, key: key), hostToken)
    }

    static func fetchPoll(link: PollLink) async throws -> DecryptedRemotePoll {
        let baseURL = Self.baseURL
        let url = baseURL.appending(path: "api/polls/\(link.id)")
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw PollWebClientError.serverError(0) }
        if http.statusCode == 410 { throw PollWebClientError.expired }
        if http.statusCode == 404 { throw PollWebClientError.notFound }
        guard http.statusCode == 200 else { throw PollWebClientError.serverError(http.statusCode) }

        let wire = try JSONDecoder().decode(GetPollResponse.self, from: data)
        let payload = try PollCrypto.decrypt(RemotePollPayload.self, from: wire.ciphertext, key: link.key)
        let decodedResponses: [RemotePollResponse] = wire.responses.compactMap { item in
            guard let plain = try? PollCrypto.decrypt(RemoteResponsePayload.self, from: item.ciphertext, key: link.key)
            else { return nil }
            let mapped = plain.answers.compactMapValues(PollAnswer.init(wireValue:))
            return RemotePollResponse(id: item.id, name: plain.name, answers: mapped)
        }
        return DecryptedRemotePoll(
            link: link,
            payload: payload,
            responses: decodedResponses,
            expiresAt: Date(timeIntervalSince1970: TimeInterval(wire.expiresAt))
        )
    }

    static func confirmPoll(
        link: PollLink,
        hostToken: String,
        confirmedStartDate: Date
    ) async throws {
        let remote = try await fetchPoll(link: link)
        guard let matchingOption = remote.payload.options.first(where: {
            abs($0.startDate.timeIntervalSince(confirmedStartDate)) < 60
        }) else {
            return
        }
        var updatedPayload = remote.payload
        updatedPayload.confirmedOptionId = matchingOption.id
        let ciphertext = try PollCrypto.encrypt(updatedPayload, key: link.key)
        let shortExpiry = Int(Date.now.addingTimeInterval(48 * 3_600).timeIntervalSince1970.rounded())

        var request = URLRequest(url: baseURL.appending(path: "api/polls/\(link.id)"))
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(hostToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(UpdatePollRequest(
            ciphertext: ciphertext,
            expiresAt: shortExpiry
        ))

        let (_, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw PollWebClientError.serverError(0)
        }
        if httpResponse.statusCode == 410 { throw PollWebClientError.expired }
        if httpResponse.statusCode == 404 { throw PollWebClientError.notFound }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw PollWebClientError.serverError(httpResponse.statusCode)
        }
    }

    static func deletePoll(link: PollLink, hostToken: String) async throws {
        var request = URLRequest(url: baseURL.appending(path: "api/polls/\(link.id)"))
        request.httpMethod = "DELETE"
        request.setValue("Bearer \(hostToken)", forHTTPHeaderField: "Authorization")

        let (_, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw PollWebClientError.serverError(0)
        }
        if httpResponse.statusCode == 404 || httpResponse.statusCode == 410 { return }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw PollWebClientError.serverError(httpResponse.statusCode)
        }
    }
}

private struct CreatePollRequest: Encodable {
    let ciphertext: String
    let hostToken: String
    let expiresAt: Int
}

private struct UpdatePollRequest: Encodable {
    let ciphertext: String
    let expiresAt: Int
}

private struct CreatePollResponse: Decodable {
    let id: String
    let expiresAt: Int

    enum CodingKeys: String, CodingKey {
        case id
        case expiresAt = "ex"
    }
}

private struct GetPollResponseItem: Decodable {
    let id: String
    let ciphertext: String

    enum CodingKeys: String, CodingKey {
        case id
        case ciphertext = "ct"
    }
}

private struct GetPollResponse: Decodable {
    let id: String
    let ciphertext: String
    let expiresAt: Int
    let responses: [GetPollResponseItem]

    enum CodingKeys: String, CodingKey {
        case id
        case ciphertext = "ct"
        case expiresAt = "ex"
        case responses = "rs"
    }
}
