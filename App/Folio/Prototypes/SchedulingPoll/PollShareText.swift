import Foundation
import Planner

enum PollShareText {
    private static var isJapanese: Bool {
        Locale.current.language.languageCode == .japanese
    }

    static func options(for poll: SchedulingPoll) -> String {
        let lines = poll.holds.enumerated().map { index, hold in
            let suffix = isJapanese ? "〜" : ""
            return "\(PollOptionNumber.symbol(for: index)) \(format(hold.startDate))\(suffix)"
        }
        let header = isJapanese ? "【\(poll.title)】候補日" : "\(poll.title): which times work for you?"
        let footer: String
        if let baseURL = PollWebClient.baseURL, let link = poll.remoteLink {
            let webURL = PollDeepLink.webURL(baseURL: baseURL, link: link).absoluteString
            footer = isJapanese ? "こちらから回答してください:\n\(webURL)" : "Respond here:\n\(webURL)"
        } else {
            footer = isJapanese ? "◯△× で返信してください" : "Reply with Yes, Maybe, or No for each."
        }
        return ([header] + lines + [footer]).joined(separator: "\n")
    }

    static func confirmation(for poll: SchedulingPoll, hold: PollHold) -> String {
        isJapanese
            ? "【\(poll.title)】\(format(hold.startDate))〜 に決まりました！"
            : "\(poll.title) is on \(format(hold.startDate)). See you there!"
    }

    private static func format(_ date: Date) -> String {
        date.formatted(.dateTime.month(.defaultDigits).day().weekday(.abbreviated).hour().minute())
    }
}
