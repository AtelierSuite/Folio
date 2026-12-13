import Foundation
import os
import Planner
import Testing

@Suite(.serialized)
struct SchedulingPollAPITests {
    private static let testBaseURL = URL(string: "https://poll.example.test")!

    private func makeMockSession(
        handler: @escaping @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)
    ) -> URLSession {
        MockPollURLProtocol.setHandler(handler)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockPollURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    @Test
    func createVoteConfirmAndDeletePollRoundTrip() async throws {
        let serverState = OSAllocatedUnfairLock(initialState: MockPollServerState())
        let session = makeMockSession { try MockPollServerRouter.handle($0, state: serverState) }
        let firstDate = Date(timeIntervalSince1970: 1_800_000_000)
        let secondDate = firstDate.addingTimeInterval(86_400)

        let created = try await PollWebClient.createPoll(
            title: "Team Dinner", location: "Shibuya", duration: 3_600,
            startDates: [secondDate, firstDate], expiryDaysAfterLast: 14,
            baseURL: Self.testBaseURL, session: session
        )
        let responseID = try await PollWebClient.submitResponse(
            link: created.link, name: "Aoi", answers: ["o1": .available, "o2": .maybe],
            voterToken: PollCrypto.generateToken(), baseURL: Self.testBaseURL, session: session
        )
        #expect(!responseID.isEmpty)

        let fetched = try await PollWebClient.fetchPoll(
            link: created.link, baseURL: Self.testBaseURL, session: session
        )
        #expect(fetched.payload.title == "Team Dinner")
        #expect(fetched.payload.options.map(\.id) == ["o1", "o2"])
        #expect(fetched.payload.confirmedOptionId == nil)
        #expect(fetched.responses.first?.name == "Aoi")
        #expect(fetched.responses.first?.answers["o1"] == .available)

        try await PollWebClient.confirmPoll(
            link: created.link, hostToken: created.hostToken, confirmedStartDate: secondDate,
            baseURL: Self.testBaseURL, session: session
        )
        let confirmed = try await PollWebClient.fetchPoll(
            link: created.link, baseURL: Self.testBaseURL, session: session
        )
        #expect(confirmed.payload.confirmedOptionId == "o2")

        try await PollWebClient.deletePoll(
            link: created.link, hostToken: created.hostToken, baseURL: Self.testBaseURL, session: session
        )
        await #expect(throws: PollWebClientError.notFound) {
            _ = try await PollWebClient.fetchPoll(link: created.link, baseURL: Self.testBaseURL, session: session)
        }
    }

    @Test
    func fetchPollMapsExpiredAndServerErrors() async {
        let link = PollLink(id: "AbCd1234EfGh", key: PollCrypto.generateKey())
        let expiredSession = makeMockSession { request in
            (HTTPURLResponse(url: request.url!, statusCode: 410, httpVersion: nil, headerFields: nil)!, Data())
        }
        await #expect(throws: PollWebClientError.expired) {
            _ = try await PollWebClient.fetchPoll(link: link, baseURL: Self.testBaseURL, session: expiredSession)
        }

        let errorSession = makeMockSession { request in
            (HTTPURLResponse(url: request.url!, statusCode: 503, httpVersion: nil, headerFields: nil)!, Data())
        }
        await #expect(throws: PollWebClientError.serverError(503)) {
            _ = try await PollWebClient.fetchPoll(link: link, baseURL: Self.testBaseURL, session: errorSession)
        }
    }

    @Test
    func pollDraftRejectsDuplicateOptionMinutes() {
        let baseDate = Date(timeIntervalSince1970: 1_800_000_000)
        var draft = PollDraft(
            isPolling: true,
            options: [
                PollOptionDraft(startDate: baseDate),
                PollOptionDraft(startDate: baseDate.addingTimeInterval(15))
            ]
        )
        #expect(draft.hasDuplicateOptionTimes)
        #expect(!draft.canSave)

        draft.options[1].startDate = baseDate.addingTimeInterval(3_600)
        #expect(!draft.hasDuplicateOptionTimes)
        #expect(draft.canSave)
        #expect(draft.expiryDays == 7)
    }

    @Test
    func bestHoldRequiresPositiveScore() {
        let firstRef = CalendarItemReference(
            externalIdentifier: nil,
            localIdentifier: "hold-1",
            calendarIdentifier: "cal",
            title: "Dinner"
        )
        let secondRef = CalendarItemReference(
            externalIdentifier: nil,
            localIdentifier: "hold-2",
            calendarIdentifier: "cal",
            title: "Dinner"
        )
        let firstHold = PollHold(id: UUID(), startDate: Date(timeIntervalSince1970: 1_800_000_000), reference: firstRef)
        let secondHold = PollHold(
            id: UUID(),
            startDate: Date(timeIntervalSince1970: 1_800_086_400),
            reference: secondRef
        )
        var poll = SchedulingPoll(
            id: UUID(),
            title: "Dinner",
            duration: 3_600,
            holds: [firstHold, secondHold],
            respondents: [
                PollRespondent(
                    id: UUID(),
                    name: "Kei",
                    answers: [firstHold.id: .unavailable, secondHold.id: .unavailable]
                )
            ]
        )
        #expect(poll.bestHoldID == nil)

        poll.respondents.append(
            PollRespondent(id: UUID(), name: "Mina", answers: [firstHold.id: .available, secondHold.id: .available])
        )
        #expect(poll.bestHoldID == nil)

        poll.respondents.append(
            PollRespondent(id: UUID(), name: "Ren", answers: [firstHold.id: .available, secondHold.id: .unavailable])
        )
        #expect(poll.bestHoldID == firstHold.id)
    }

    @Test
    func slotSuggesterSkipsTakenDaysAndBusyEvents() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 9, minute: 0))!
        let preferredStart = calendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 19, minute: 0))!
        let busyEvent = CalendarEvent(
            reference: CalendarItemReference(
                externalIdentifier: nil,
                localIdentifier: "busy-1",
                calendarIdentifier: "cal",
                title: "Busy"
            ),
            calendarIdentifier: "cal",
            title: "Busy",
            startDate: calendar.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 19, minute: 0))!,
            endDate: calendar.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 20, minute: 0))!,
            isAllDay: false,
            color: PlannerColor(red: 0, green: 0, blue: 1)
        )

        let suggestions = PollSlotSuggester.suggestions(
            around: preferredStart,
            duration: 3_600,
            busy: [busyEvent],
            excluding: [preferredStart],
            count: 2,
            calendar: calendar,
            now: now
        )
        #expect(suggestions.count == 2)
        #expect(!suggestions.contains { calendar.isDate($0, inSameDayAs: preferredStart) })
        let busySlot = DateInterval(start: busyEvent.startDate, end: busyEvent.endDate)
        #expect(!suggestions.contains { DateInterval(start: $0, duration: 3_600).intersects(busySlot) })
    }
}

private struct MockPollServerState {
    var ciphertext: String?
    var hostToken: String?
    var expiresAt: Int = 0
    var responses: [(id: String, ciphertext: String)] = []
}

private enum MockPollServerRouter {
    static func handle(
        _ request: URLRequest,
        state: OSAllocatedUnfairLock<MockPollServerState>
    ) throws -> (HTTPURLResponse, Data) {
        let url = request.url!
        let method = request.httpMethod ?? "GET"
        let body = bodyData(from: request)

        switch (method, url.path) {
        case ("POST", "/api/polls"):
            return try handleCreate(url: url, body: body, state: state)
        case ("POST", "/api/polls/PollTest1234/responses"):
            return try handleSubmitResponse(url: url, body: body, state: state)
        case ("GET", "/api/polls/PollTest1234"):
            return try handleGet(url: url, state: state)
        case ("PATCH", "/api/polls/PollTest1234"):
            return try handlePatch(request: request, url: url, body: body, state: state)
        case ("DELETE", "/api/polls/PollTest1234"):
            return handleDelete(request: request, url: url, state: state)
        default:
            return (HTTPURLResponse(url: url, statusCode: 404, httpVersion: nil, headerFields: nil)!, Data())
        }
    }

    private static func handleCreate(
        url: URL,
        body: Data,
        state: OSAllocatedUnfairLock<MockPollServerState>
    ) throws -> (HTTPURLResponse, Data) {
        let json = try JSONSerialization.jsonObject(with: body) as? [String: Any] ?? [:]
        let ciphertext = json["ciphertext"] as? String
        let hostToken = json["hostToken"] as? String
        let expiresAt = json["expiresAt"] as? Int ?? 0
        state.withLock { current in
            current.ciphertext = ciphertext
            current.hostToken = hostToken
            current.expiresAt = expiresAt
        }
        let payload = try JSONSerialization.data(withJSONObject: ["id": "PollTest1234", "ex": expiresAt])
        return (HTTPURLResponse(url: url, statusCode: 201, httpVersion: nil, headerFields: nil)!, payload)
    }

    private static func handleSubmitResponse(
        url: URL,
        body: Data,
        state: OSAllocatedUnfairLock<MockPollServerState>
    ) throws -> (HTTPURLResponse, Data) {
        let json = try JSONSerialization.jsonObject(with: body) as? [String: Any] ?? [:]
        let ciphertext = json["ciphertext"] as? String ?? ""
        state.withLock { current in
            current.responses.append((id: "resp-1", ciphertext: ciphertext))
        }
        let payload = try JSONSerialization.data(withJSONObject: ["id": "resp-1", "up": 1_800_000_000])
        return (HTTPURLResponse(url: url, statusCode: 201, httpVersion: nil, headerFields: nil)!, payload)
    }

    private static func handleGet(
        url: URL,
        state: OSAllocatedUnfairLock<MockPollServerState>
    ) throws -> (HTTPURLResponse, Data) {
        let snapshot = state.withLock { $0 }
        guard let ciphertext = snapshot.ciphertext else {
            return (HTTPURLResponse(url: url, statusCode: 404, httpVersion: nil, headerFields: nil)!, Data())
        }
        let responses = snapshot.responses.map { ["id": $0.id, "ct": $0.ciphertext] }
        let payload = try JSONSerialization.data(withJSONObject: [
            "id": "PollTest1234",
            "ct": ciphertext,
            "ex": snapshot.expiresAt,
            "rs": responses
        ])
        return (HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!, payload)
    }

    private static func handlePatch(
        request: URLRequest,
        url: URL,
        body: Data,
        state: OSAllocatedUnfairLock<MockPollServerState>
    ) throws -> (HTTPURLResponse, Data) {
        let authHeader = request.value(forHTTPHeaderField: "Authorization")
        let expectedToken = state.withLock { $0.hostToken }
        guard let expectedToken, authHeader == "Bearer \(expectedToken)" else {
            return (HTTPURLResponse(url: url, statusCode: 403, httpVersion: nil, headerFields: nil)!, Data())
        }
        let json = try JSONSerialization.jsonObject(with: body) as? [String: Any] ?? [:]
        let ciphertext = json["ciphertext"] as? String
        let expiresAt = json["expiresAt"] as? Int ?? 0
        state.withLock { current in
            current.ciphertext = ciphertext
            current.expiresAt = expiresAt
        }
        let payload = try JSONSerialization.data(withJSONObject: ["id": "PollTest1234", "ex": expiresAt])
        return (HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!, payload)
    }

    private static func handleDelete(
        request: URLRequest,
        url: URL,
        state: OSAllocatedUnfairLock<MockPollServerState>
    ) -> (HTTPURLResponse, Data) {
        let authHeader = request.value(forHTTPHeaderField: "Authorization")
        let expectedToken = state.withLock { $0.hostToken }
        guard let expectedToken, authHeader == "Bearer \(expectedToken)" else {
            return (HTTPURLResponse(url: url, statusCode: 403, httpVersion: nil, headerFields: nil)!, Data())
        }
        state.withLock { current in
            current.ciphertext = nil
            current.responses = []
        }
        return (HTTPURLResponse(url: url, statusCode: 204, httpVersion: nil, headerFields: nil)!, Data())
    }

    private static func bodyData(from request: URLRequest) -> Data {
        if let body = request.httpBody {
            return body
        }
        guard let stream = request.httpBodyStream else { return Data() }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4_096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count > 0 {
                data.append(buffer, count: count)
            } else {
                break
            }
        }
        return data
    }
}

private final class MockPollURLProtocol: URLProtocol, @unchecked Sendable {
    private static let handlerLock = OSAllocatedUnfairLock<(@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?>(
        initialState: nil
    )

    static func setHandler(_ handler: @escaping @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)) {
        handlerLock.withLock { $0 = handler }
    }

    override static func canInit(with request: URLRequest) -> Bool { true }

    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handlerLock.withLock({ $0 }) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
