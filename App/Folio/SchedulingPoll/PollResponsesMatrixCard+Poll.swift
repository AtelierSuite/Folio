import Planner
import SwiftUI

extension PollResponsesMatrixCard {
    init(poll: SchedulingPoll, isConfirmDisabled: Bool, onConfirm: @escaping (PollHold) -> Void) {
        self.init(
            optionDates: poll.holds.map(\.startDate),
            bestOptionIndex: poll.holds.firstIndex { $0.id == poll.bestHoldID },
            rows: poll.respondents.map { respondent in
                PollResponseMatrixRow(
                    id: respondent.id.uuidString,
                    name: respondent.name,
                    answers: poll.holds.map { respondent.answers[$0.id] }
                )
            },
            totals: poll.holds.map { poll.count(of: .available, for: $0) },
            isConfirmDisabled: isConfirmDisabled
        ) { index in
            guard !isConfirmDisabled, poll.holds.indices.contains(index) else { return }
            onConfirm(poll.holds[index])
        }
    }

    init(remotePoll poll: DecryptedRemotePoll, onConfirmOption: ((Int) -> Void)? = nil) {
        self.init(
            optionDates: poll.payload.options.map(\.startDate),
            bestOptionIndex: poll.bestOptionIndex,
            rows: poll.responses.map { response in
                PollResponseMatrixRow(
                    id: response.id,
                    name: response.name,
                    answers: poll.payload.options.map { response.answers[$0.id] }
                )
            },
            totals: poll.payload.options.map(poll.availableCount(for:)),
            onConfirmOption: onConfirmOption
        )
    }
}
