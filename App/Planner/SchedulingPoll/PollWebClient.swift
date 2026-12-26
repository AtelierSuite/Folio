import Foundation

public struct RemotePollOption: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let start: TimeInterval

    public init(id: String, start: TimeInterval) {
        self.id = id
        self.start = start
    }

    public var startDate: Date { Date(timeIntervalSince1970: start) }
}

public struct RemotePollPayload: Codable, Hashable, Sendable {
    public let version: Int
    public let title: String
    public let location: String?
    public let duration: TimeInterval
    public let options: [RemotePollOption]
    public var confirmedOptionId: String?

    public init(
        version: Int,
        title: String,
        location: String?,
        duration: TimeInterval,
        options: [RemotePollOption],
        confirmedOptionId: String? = nil
    ) {
        self.version = version
        self.title = title
        self.location = location
        self.duration = duration
        self.options = options
        self.confirmedOptionId = confirmedOptionId
    }

    enum CodingKeys: String, CodingKey {
        case version = "v"
        case title
        case location
        case duration
        case options
        case confirmedOptionId
    }
}

public struct RemoteResponsePayload: Codable, Hashable, Sendable {
    public let version: Int
    public let name: String
    public let answers: [String: String]

    public init(version: Int, name: String, answers: [String: String]) {
        self.version = version
        self.name = name
        self.answers = answers
    }

    enum CodingKeys: String, CodingKey {
        case version = "v"
        case name
        case answers
    }
}

public struct RemotePollResponse: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let answers: [String: PollAnswer]

    public init(id: String, name: String, answers: [String: PollAnswer]) {
        self.id = id
        self.name = name
        self.answers = answers
    }
}

public struct DecryptedRemotePoll: Hashable, Sendable {
    public let link: PollLink
    public let payload: RemotePollPayload
    public let responses: [RemotePollResponse]
    public let expiresAt: Date

    public init(
        link: PollLink,
        payload: RemotePollPayload,
        responses: [RemotePollResponse],
        expiresAt: Date
    ) {
        self.link = link
        self.payload = payload
        self.responses = responses
        self.expiresAt = expiresAt
    }
}

public enum PollWebClientError: LocalizedError, Equatable, Sendable {
    case notConfigured
    case expired
    case notFound
    case serverError(Int)

    public var errorDescription: String? {
        switch self {
        case .notConfigured: String(localized: "Error.NotConfigured", table: "SchedulingPoll", bundle: #bundle)
        case .expired: String(localized: "Error.Expired", table: "SchedulingPoll", bundle: #bundle)
        case .notFound: String(localized: "Error.NotFound", table: "SchedulingPoll", bundle: #bundle)
        case let .serverError(code):
            String(localized: "Error.Server \(code)", table: "SchedulingPoll", bundle: #bundle)
        }
    }
}

public enum PollWebClient {
    public static let baseURLDefaultsKey = "SchedulingPoll.BaseURL"
    public static let baseURLLaunchArgument = "-FolioPollBaseURL"
    public static let defaultLocalBaseURL = URL(string: "http://127.0.0.1:8787")!

    public static var baseURL: URL {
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

    public static func createPoll(
        title: String,
        location: String?,
        duration: TimeInterval,
        startDates: [Date],
        expiryDaysAfterLast: Int = 7,
        baseURL: URL? = nil,
        session: URLSession = .shared
    ) async throws -> (link: PollLink, hostToken: String) {
        let resolvedBaseURL = baseURL ?? Self.baseURL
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

        var request = URLRequest(url: resolvedBaseURL.appending(path: "api/polls"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(CreatePollRequest(
            ciphertext: ciphertext,
            hostToken: hostToken,
            expiresAt: expiresAt
        ))

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else { throw PollWebClientError.serverError(0) }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw PollWebClientError.serverError(httpResponse.statusCode)
        }
        let created = try JSONDecoder().decode(CreatePollResponse.self, from: data)
        return (PollLink(id: created.id, key: key), hostToken)
    }

    public static func fetchPoll(
        link: PollLink,
        baseURL: URL? = nil,
        session: URLSession = .shared
    ) async throws -> DecryptedRemotePoll {
        let resolvedBaseURL = baseURL ?? Self.baseURL
        let url = resolvedBaseURL.appending(path: "api/polls/\(link.id)")
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else { throw PollWebClientError.serverError(0) }
        if httpResponse.statusCode == 410 { throw PollWebClientError.expired }
        if httpResponse.statusCode == 404 { throw PollWebClientError.notFound }
        guard httpResponse.statusCode == 200 else { throw PollWebClientError.serverError(httpResponse.statusCode) }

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

    @discardableResult
    public static func submitResponse(
        link: PollLink,
        name: String,
        answers: [String: PollAnswer],
        voterToken: String,
        baseURL: URL? = nil,
        session: URLSession = .shared
    ) async throws -> String {
        let resolvedBaseURL = baseURL ?? Self.baseURL
        let wireAnswers = answers.mapValues(\.wireValue)
        let payload = RemoteResponsePayload(version: 1, name: name, answers: wireAnswers)
        let ciphertext = try PollCrypto.encrypt(payload, key: link.key)

        var request = URLRequest(url: resolvedBaseURL.appending(path: "api/polls/\(link.id)/responses"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(SubmitResponseRequest(
            ciphertext: ciphertext,
            voterToken: voterToken
        ))

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else { throw PollWebClientError.serverError(0) }
        if httpResponse.statusCode == 410 { throw PollWebClientError.expired }
        if httpResponse.statusCode == 404 { throw PollWebClientError.notFound }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw PollWebClientError.serverError(httpResponse.statusCode)
        }
        let submitted = try JSONDecoder().decode(SubmitResponseResult.self, from: data)
        return submitted.id
    }

    public static func confirmPoll(
        link: PollLink,
        hostToken: String,
        confirmedStartDate: Date,
        baseURL: URL? = nil,
        session: URLSession = .shared
    ) async throws {
        let resolvedBaseURL = baseURL ?? Self.baseURL
        let remote = try await fetchPoll(link: link, baseURL: resolvedBaseURL, session: session)
        guard let matchingOption = remote.payload.options.first(where: {
            abs($0.startDate.timeIntervalSince(confirmedStartDate)) < 60
        }) else {
            return
        }
        var updatedPayload = remote.payload
        updatedPayload.confirmedOptionId = matchingOption.id
        let ciphertext = try PollCrypto.encrypt(updatedPayload, key: link.key)
        let shortExpiry = Int(Date.now.addingTimeInterval(48 * 3_600).timeIntervalSince1970.rounded())

        var request = URLRequest(url: resolvedBaseURL.appending(path: "api/polls/\(link.id)"))
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(hostToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(UpdatePollRequest(
            ciphertext: ciphertext,
            expiresAt: shortExpiry
        ))

        let (_, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw PollWebClientError.serverError(0)
        }
        if httpResponse.statusCode == 410 { throw PollWebClientError.expired }
        if httpResponse.statusCode == 404 { throw PollWebClientError.notFound }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw PollWebClientError.serverError(httpResponse.statusCode)
        }
    }

    public static func deletePoll(
        link: PollLink,
        hostToken: String,
        baseURL: URL? = nil,
        session: URLSession = .shared
    ) async throws {
        let resolvedBaseURL = baseURL ?? Self.baseURL
        var request = URLRequest(url: resolvedBaseURL.appending(path: "api/polls/\(link.id)"))
        request.httpMethod = "DELETE"
        request.setValue("Bearer \(hostToken)", forHTTPHeaderField: "Authorization")

        let (_, response) = try await session.data(for: request)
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

private struct SubmitResponseRequest: Encodable {
    let ciphertext: String
    let voterToken: String
}

private struct SubmitResponseResult: Decodable {
    let id: String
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
