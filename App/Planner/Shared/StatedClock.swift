import Foundation

public enum StatedClock {
    public static func start(in request: String, proposed: Date, end: Date?, calendar: Calendar) -> Date? {
        let text = request.folding(options: [.widthInsensitive, .caseInsensitive], locale: nil)
        let clocks = text.matches(of: /(?:^|[^0-9:])([0-9]{1,2}):([0-9]{2})(?![0-9:])(?:\s*([ap])\.?m\.?)?/)
        guard let first = clocks.first else { return proposed }
        guard let hour = Int(first.1), let minute = Int(first.2), hour < 24, minute < 60 else { return nil }
        let rest = text[..<first.range.lowerBound] + text[first.range.upperBound...]
        if first.3 == nil, rest.contains(where: \.isNumber) { return proposed }
        let fixed: Int
        if let period = first.3 {
            guard (1...12).contains(hour) else { return nil }
            fixed = hour % 12 + (period == "p" ? 12 : 0)
        } else if hour == 12, calendar.component(.hour, from: proposed) == 0 {
            fixed = 0
        } else if (1...11).contains(hour), calendar.component(.hour, from: proposed) >= 12 {
            fixed = hour + 12
        } else {
            fixed = hour
        }
        if clocks.count == 1, let end, calendar.component(.minute, from: end) == minute {
            let endHour = calendar.component(.hour, from: end)
            if endHour == fixed || (first.3 == nil && endHour % 12 == hour % 12) { return proposed }
        }
        guard let result = calendar.date(
            bySettingHour: fixed, minute: minute, second: 0, of: proposed, matchingPolicy: .strict
        ), calendar.isDate(result, inSameDayAs: proposed) else { return nil }
        return result
    }
}
