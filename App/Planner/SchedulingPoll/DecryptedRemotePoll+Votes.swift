import Foundation

extension DecryptedRemotePoll {
    public func availableCount(for option: RemotePollOption) -> Int {
        responses.filter { $0.answers[option.id] == .available }.count
    }

    public var bestOptionIndex: Int? {
        var bestIndex: Int?
        var bestScore = 0
        for (index, option) in payload.options.enumerated() {
            let score = responses.reduce(0) { sum, response in
                switch response.answers[option.id] {
                case .available: sum + 2
                case .maybe: sum + 1
                case .unavailable: sum - 3
                case nil: sum
                }
            }
            if score > bestScore {
                bestScore = score
                bestIndex = index
            }
        }
        return bestIndex
    }
}
