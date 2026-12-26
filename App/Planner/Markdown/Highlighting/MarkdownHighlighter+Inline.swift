import Foundation

extension MarkdownHighlighter {
    private static let inlineCode = expression(#"(`+)(?!`)(.+?)(?<!`)\1(?!`)"#)
    private static let link = expression(#"!?\[([^\]\n]*)\]\(((?:\([^()\n]*\)|[^)\n])*)\)"#)
    private static let bold = expression(#"(\*\*|__)(?=\S)(.+?)(?<=\S)\1"#)
    private static let italic = expression(
        #"(?<![*\w])\*(?![*\s])(.+?)(?<![*\s])\*(?![*\w])|(?<![_\w])_(?![_\s])(.+?)(?<![_\s])_(?![_\w])"#
    )
    private static let strikethrough = expression(#"~~(?=\S)(.+?)(?<=\S)~~"#)

    private struct InlineSignals {
        var hasBacktick = false
        var hasBracket = false
        var hasEmphasis = false
        var hasTilde = false

        var isEmpty: Bool {
            !(hasBacktick || hasBracket || hasEmphasis || hasTilde)
        }
    }

    mutating func scanInline(_ range: NSRange) {
        guard range.length > 0 else { return }
        let signals = inlineSignals(in: range)
        guard !signals.isEmpty else { return }
        let codeRanges = signals.hasBacktick ? scanInlineCode(in: range) : []
        let isOutsideCode = { (match: NSTextCheckingResult) in
            !codeRanges.contains { NSIntersectionRange($0, match.range).length > 0 }
        }
        if signals.hasBracket {
            for match in matches(of: Self.link, in: range) where isOutsideCode(match) {
                let label = match.range(at: 1)
                add(.syntax, NSRange(location: match.range.location, length: label.location - match.range.location))
                add(.link, label)
                add(.syntax, NSRange(location: NSMaxRange(label), length: NSMaxRange(match.range) - NSMaxRange(label)))
            }
        }
        if signals.hasEmphasis {
            for match in matches(of: Self.bold, in: range) where isOutsideCode(match) {
                addWrapped(.bold, match, markerLength: 2)
            }
            for match in matches(of: Self.italic, in: range) where isOutsideCode(match) {
                addWrapped(.italic, match, markerLength: 1)
            }
        }
        if signals.hasTilde {
            for match in matches(of: Self.strikethrough, in: range) where isOutsideCode(match) {
                addWrapped(.strikethrough, match, markerLength: 2)
            }
        }
    }

    private func inlineSignals(in range: NSRange) -> InlineSignals {
        var signals = InlineSignals()
        let end = NSMaxRange(range)
        for index in range.location..<end {
            switch text.character(at: index) {
            case 96: signals.hasBacktick = true
            case 91: signals.hasBracket = true
            case 42, 95: signals.hasEmphasis = true
            case 126: signals.hasTilde = true
            default: break
            }
        }
        return signals
    }

    private mutating func scanInlineCode(in range: NSRange) -> [NSRange] {
        var codeRanges: [NSRange] = []
        for match in matches(of: Self.inlineCode, in: range) {
            let markerLength = match.range(at: 1).length
            add(.inlineCode, match.range)
            add(.syntax, NSRange(location: match.range.location, length: markerLength))
            add(.syntax, NSRange(location: NSMaxRange(match.range) - markerLength, length: markerLength))
            codeRanges.append(match.range)
        }
        return codeRanges
    }

    private func matches(of expression: NSRegularExpression, in range: NSRange) -> [NSTextCheckingResult] {
        expression.matches(in: source, range: range)
    }

    private mutating func addWrapped(_ kind: MarkdownHighlight.Kind, _ match: NSTextCheckingResult, markerLength: Int) {
        add(kind, match.range)
        add(.syntax, NSRange(location: match.range.location, length: markerLength))
        add(.syntax, NSRange(location: NSMaxRange(match.range) - markerLength, length: markerLength))
    }
}
