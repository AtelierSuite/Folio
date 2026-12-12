import Foundation
import Planner

enum PollAnswer: String, Codable, CaseIterable {
    case available
    case maybe
    case unavailable

    init?(wireValue: String) {
        switch wireValue {
        case "yes": self = .available
        case "maybe": self = .maybe
        case "no": self = .unavailable
        default: return nil
        }
    }

    var wireValue: String {
        switch self {
        case .available: "yes"
        case .maybe: "maybe"
        case .unavailable: "no"
        }
    }

    var symbol: String {
        switch self {
        case .available: "◯"
        case .maybe: "△"
        case .unavailable: "×"
        }
    }

    var localizedLabel: String {
        if Locale.current.language.languageCode == .japanese {
            return symbol
        }
        return switch self {
        case .available: "Yes"
        case .maybe: "Maybe"
        case .unavailable: "No"
        }
    }

    var next: PollAnswer? {
        switch self {
        case .available: .maybe
        case .maybe: .unavailable
        case .unavailable: nil
        }
    }
}

struct PollHold: Codable, Identifiable, Hashable {
    let id: UUID
    let startDate: Date
    let reference: CalendarItemReference
}

struct PollRespondent: Codable, Identifiable, Hashable {
    let id: UUID
    var name: String
    var answers: [UUID: PollAnswer]
}

struct SchedulingPoll: Codable, Identifiable, Hashable {
    let id: UUID
    var title: String
    var duration: TimeInterval
    var holds: [PollHold]
    var respondents: [PollRespondent] = []
    var confirmedHoldID: UUID?
    var remoteLink: PollLink?
    var hostToken: String?

    func count(of answer: PollAnswer, for hold: PollHold) -> Int {
        respondents.filter { $0.answers[hold.id] == answer }.count
    }

    func score(for hold: PollHold) -> Int {
        count(of: .available, for: hold) * 2 + count(of: .maybe, for: hold) - count(of: .unavailable, for: hold) * 3
    }

    var bestHoldID: UUID? {
        guard !respondents.isEmpty else { return nil }
        return holds.max { score(for: $0) < score(for: $1) }?.id
    }

    func contains(_ reference: CalendarItemReference) -> Bool {
        holds.contains { $0.reference.localIdentifier == reference.localIdentifier }
    }
}
