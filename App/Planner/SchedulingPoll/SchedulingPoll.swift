import Foundation

public enum PollAnswer: String, Codable, CaseIterable, Sendable {
    case available
    case maybe
    case unavailable

    public init?(wireValue: String) {
        switch wireValue {
        case "yes": self = .available
        case "maybe": self = .maybe
        case "no": self = .unavailable
        default: return nil
        }
    }

    public var wireValue: String {
        switch self {
        case .available: "yes"
        case .maybe: "maybe"
        case .unavailable: "no"
        }
    }

    public var symbol: String {
        switch self {
        case .available: "◯"
        case .maybe: "△"
        case .unavailable: "×"
        }
    }

    public var next: PollAnswer? {
        switch self {
        case .available: .maybe
        case .maybe: .unavailable
        case .unavailable: nil
        }
    }
}

public struct PollHold: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public let startDate: Date
    public let reference: CalendarItemReference

    public init(id: UUID, startDate: Date, reference: CalendarItemReference) {
        self.id = id
        self.startDate = startDate
        self.reference = reference
    }
}

public struct PollRespondent: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var answers: [UUID: PollAnswer]

    public init(id: UUID, name: String, answers: [UUID: PollAnswer]) {
        self.id = id
        self.name = name
        self.answers = answers
    }
}

public struct SchedulingPoll: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public var title: String
    public var duration: TimeInterval
    public var holds: [PollHold]
    public var respondents: [PollRespondent] = []
    public var confirmedHoldID: UUID?
    public var remoteLink: PollLink?
    public var hostToken: String?

    public init(
        id: UUID,
        title: String,
        duration: TimeInterval,
        holds: [PollHold],
        respondents: [PollRespondent] = [],
        confirmedHoldID: UUID? = nil,
        remoteLink: PollLink? = nil,
        hostToken: String? = nil
    ) {
        self.id = id
        self.title = title
        self.duration = duration
        self.holds = holds
        self.respondents = respondents
        self.confirmedHoldID = confirmedHoldID
        self.remoteLink = remoteLink
        self.hostToken = hostToken
    }

    public func count(of answer: PollAnswer, for hold: PollHold) -> Int {
        respondents.filter { $0.answers[hold.id] == answer }.count
    }

    public func score(for hold: PollHold) -> Int {
        count(of: .available, for: hold) * 2 + count(of: .maybe, for: hold) - count(of: .unavailable, for: hold) * 3
    }

    public var bestHoldID: UUID? {
        guard !respondents.isEmpty else { return nil }
        guard let best = holds.max(by: { score(for: $0) < score(for: $1) }), score(for: best) > 0 else {
            return nil
        }
        return best.id
    }

    public func contains(_ reference: CalendarItemReference) -> Bool {
        holds.contains { $0.reference.localIdentifier == reference.localIdentifier }
    }
}
