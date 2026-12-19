import Foundation

public nonisolated enum WeekdayMention {
    /// The next date of the only weekday named in `text`, as on-device models miscount weekdays.
    public static func resolve(
        in text: String, now: Date, calendar: Calendar, locale: Locale
    ) -> (name: String, date: Date)? {
        let text = text.lowercased()
        var english = calendar
        english.locale = Locale(identifier: "en_US_POSIX")
        var local = calendar
        local.locale = locale
        let chinese = locale.language.languageCode == .chinese
        var matches: [(weekday: Int, name: String)] = []
        for index in 0..<7 {
            var names = [english.weekdaySymbols[index].lowercased(), local.weekdaySymbols[index].lowercased()]
            names.append(String(Array("日月火水木金土")[index]) + "曜")
            if chinese {
                let days = index == 0 ? ["日", "天"] : [String(Array("日一二三四五六")[index])]
                names += ["周", "週", "星期", "礼拜", "禮拜"].flatMap { prefix in days.map { prefix + $0 } }
            }
            if let name = names.first(where: text.contains) { matches.append((index + 1, name)) }
        }
        guard matches.count == 1, let match = matches.first,
              match.weekday != calendar.component(.weekday, from: now),
              let date = calendar.nextDate(
                after: now, matching: DateComponents(weekday: match.weekday), matchingPolicy: .nextTime
              )
        else { return nil }
        return (match.name, date)
    }
}
