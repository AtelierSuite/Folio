import Foundation

/// Every file name a note could be pointing at, percent-decoded and lowercased: link targets, `![[wiki embeds]]`,
/// HTML `src` attributes and any other token that looks like a file name. It deliberately finds more than it
/// needs, so cleanup never removes a file a note uses.
public enum MarkdownFileNames {
    private static let fileToken = MarkdownHighlighter.expression(#"[^/\\\s()\[\]|"'<>=]+\.[A-Za-z0-9]{2,5}"#)
    private static let referenceTarget = MarkdownHighlighter.expression(#"(?m)^[ \t]*\[[^\n]+\]:[ \t]*([^\n]+)"#)
    private static let delimitedTarget = MarkdownHighlighter.expression(
        #"\[\[((?:[^\]|#\n]|\](?!\]))+)|(?:src|href)\s*=\s*(?:"([^"\n]+)"|'([^'\n]+)')"#
    )
    private static let linkTitle = MarkdownHighlighter.expression(
        #"\s+(?:"[^"\n]*"|'[^'\n]*'|\([^)\n]*\))\s*$"#
    )
    private static let asciiPunctuation = CharacterSet(charactersIn: ##"!"#$%&'()*+,-./:;<=>?@[\]^_`{|}~"##)
    private static let maxFallbackTargets = 8
    private static let maxParenDepth = 32

    public static func names(in text: String) -> Set<String> {
        var names = Set<String>()
        for target in captures(of: delimitedTarget, in: text) {
            insertName(ofTarget: target, into: &names)
        }
        for target in captures(of: referenceTarget, in: text) {
            insertName(ofTarget: target, into: &names)
        }
        for target in inlineLinkTargets(in: text) {
            insertName(ofTarget: target, into: &names)
        }
        for candidate in [text, text.removingPercentEncoding ?? text] {
            let nsCandidate = candidate as NSString
            for match in fileToken.matches(in: candidate, range: NSRange(location: 0, length: nsCandidate.length)) {
                names.insert(nsCandidate.substring(with: match.range).lowercased())
            }
        }
        return names
    }

    static func inlineLinkTargets(in text: String) -> [String] {
        var targets: [String] = []
        var searchStart = text.startIndex
        var lineEnd = text.startIndex
        while let marker = text.range(of: "](", range: searchStart..<text.endIndex) {
            let contentStart = marker.upperBound
            searchStart = contentStart
            if contentStart >= lineEnd {
                lineEnd = text[contentStart...].firstIndex(of: "\n") ?? text.endIndex
            }
            targets.append(contentsOf: extractInlineTargets(from: text[contentStart..<lineEnd]))
        }
        return targets
    }

    private static func extractInlineTargets(from lineSlice: Substring) -> [String] {
        var start = lineSlice.startIndex
        while start < lineSlice.endIndex && isHorizontalWhitespace(lineSlice[start]) {
            start = lineSlice.index(after: start)
        }
        guard start < lineSlice.endIndex else { return [] }
        let remaining = lineSlice[start...]
        if remaining[start] == "<", let target = angleBracketTarget(in: remaining) {
            return [target]
        }
        return balancedTargets(in: remaining)
    }

    private static func angleBracketTarget(in remaining: Substring) -> String? {
        let innerStart = remaining.index(after: remaining.startIndex)
        var cursor = innerStart
        var isEscaped = false
        while cursor < remaining.endIndex {
            let character = remaining[cursor]
            if isEscaped {
                isEscaped = false
            } else if character == "\\" {
                isEscaped = true
            } else if character == ">" {
                return String(remaining[innerStart..<cursor])
            }
            cursor = remaining.index(after: cursor)
        }
        return nil
    }

    private static func balancedTargets(in remaining: Substring) -> [String] {
        var cursor = remaining.startIndex
        var parenDepth = 0
        var activeQuote: Character?
        var isEscaped = false
        var previousWasWhitespace = false
        var fallbackClosers: [Substring.Index] = []

        while cursor < remaining.endIndex {
            let character = remaining[cursor]
            recordFallbackCloser(character, at: cursor, into: &fallbackClosers)
            if isEscaped {
                isEscaped = false
                previousWasWhitespace = false
            } else if character == "\\" {
                isEscaped = true
                previousWasWhitespace = false
            } else if let quote = activeQuote {
                if character == quote { activeQuote = nil }
                previousWasWhitespace = false
            } else if isQuote(character) && previousWasWhitespace {
                activeQuote = character
                previousWasWhitespace = false
            } else if character == "(" {
                parenDepth += 1
                if parenDepth > maxParenDepth { break }
                previousWasWhitespace = false
            } else if character == ")" {
                if parenDepth == 0 {
                    return [String(remaining[..<cursor])]
                        + trailingUnbalancedTargets(in: remaining, after: cursor)
                }
                parenDepth -= 1
                previousWasWhitespace = false
            } else {
                previousWasWhitespace = isHorizontalWhitespace(character)
            }
            cursor = remaining.index(after: cursor)
        }

        return fallbackClosers.map { String(remaining[..<$0]) }
    }

    private static func recordFallbackCloser(
        _ character: Character,
        at index: Substring.Index,
        into fallbackClosers: inout [Substring.Index]
    ) {
        if character == ")", fallbackClosers.count < maxFallbackTargets {
            fallbackClosers.append(index)
        }
    }

    private static func isHorizontalWhitespace(_ character: Character) -> Bool {
        character == " " || character == "\t"
    }

    private static func isQuote(_ character: Character) -> Bool {
        character == "\"" || character == "'"
    }

    private static func trailingUnbalancedTargets(
        in remaining: Substring,
        after closingParen: Substring.Index
    ) -> [String] {
        var targets: [String] = []
        var cursor = remaining.index(after: closingParen)
        while cursor < remaining.endIndex, targets.count < maxFallbackTargets {
            let character = remaining[cursor]
            if isHorizontalWhitespace(character) {
                break
            }
            if character == ")" {
                targets.append(String(remaining[..<cursor]))
            }
            cursor = remaining.index(after: cursor)
        }
        return targets
    }

    private static func captures(of expression: NSRegularExpression, in text: String) -> [String] {
        let source = text as NSString
        return expression.matches(in: text, range: NSRange(location: 0, length: source.length)).compactMap { match in
            (1..<match.numberOfRanges).lazy
                .map { match.range(at: $0) }
                .first { $0.location != NSNotFound }
                .map { source.substring(with: $0) }
        }
    }

    private static func insertName(ofTarget target: String, into names: inout Set<String>) {
        let source = target as NSString
        let untitled = linkTitle.stringByReplacingMatches(
            in: target,
            range: NSRange(location: 0, length: source.length),
            withTemplate: ""
        )
        insertBasename(of: untitled, into: &names)
        if untitled != target {
            insertBasename(of: target, into: &names)
        }
    }

    private static func insertBasename(of rawPath: String, into names: inout Set<String>) {
        let path = rawPath.trimmingCharacters(in: CharacterSet(charactersIn: "<>").union(.whitespaces))
        let unescaped = unescapingMarkdown(path)
        let candidates = unescaped == path ? [path] : [path, unescaped]
        for candidate in candidates {
            let decoded = candidate.removingPercentEncoding ?? candidate
            guard let lastSegment = decoded.split(separator: "/").last else { continue }
            let trimmed = lastSegment.trimmingCharacters(in: .whitespaces).lowercased()
            guard !trimmed.isEmpty else { continue }
            names.insert(trimmed)
            if let suffixStart = trimmed.firstIndex(where: { $0 == "?" || $0 == "#" }) {
                let withoutSuffix = trimmed[..<suffixStart].trimmingCharacters(in: .whitespaces)
                if !withoutSuffix.isEmpty {
                    names.insert(withoutSuffix)
                }
            }
        }
    }

    private static func unescapingMarkdown(_ text: String) -> String {
        guard text.contains("\\") else { return text }
        var result = ""
        result.reserveCapacity(text.count)
        var cursor = text.startIndex
        while cursor < text.endIndex {
            let next = text.index(after: cursor)
            if text[cursor] == "\\",
               next < text.endIndex,
               let scalar = text[next].unicodeScalars.first,
               text[next].unicodeScalars.count == 1,
               asciiPunctuation.contains(scalar) {
                result.append(text[next])
                cursor = text.index(after: next)
            } else {
                result.append(text[cursor])
                cursor = next
            }
        }
        return result
    }
}
