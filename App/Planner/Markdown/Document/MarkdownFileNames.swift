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
    static let maxInlineTargetUTF8Length = 1_024

    public static func names(in text: String) -> Set<String> {
        var names = Set<String>()
        for target in captures(of: delimitedTarget, in: text) {
            insertName(ofTarget: target[...], into: &names)
        }
        for target in captures(of: referenceTarget, in: text) {
            insertName(ofTarget: target[...], into: &names)
        }
        forEachInlineLinkTarget(in: text) { target in
            insertName(ofTarget: target, into: &names)
        }
        let decodedText = text.utf8.contains(0x25) ? (text.removingPercentEncoding ?? text) : text
        let candidates = decodedText == text ? [text] : [text, decodedText]
        for candidate in candidates {
            let nsCandidate = candidate as NSString
            for match in fileToken.matches(in: candidate, range: NSRange(location: 0, length: nsCandidate.length)) {
                names.insert(nsCandidate.substring(with: match.range).lowercased())
            }
        }
        return names
    }

    static func inlineLinkTargets(in text: String) -> [String] {
        var targets: [String] = []
        forEachInlineLinkTarget(in: text) { target in
            targets.append(String(target))
        }
        return targets
    }

    private static func forEachInlineLinkTarget(in text: String, _ visit: (Substring) -> Void) {
        var searchStart = text.startIndex
        var lineEnd = text.startIndex
        while let marker = text.range(of: "](", range: searchStart..<text.endIndex) {
            let contentStart = marker.upperBound
            searchStart = contentStart
            if contentStart >= lineEnd {
                lineEnd = text[contentStart...].firstIndex(of: "\n") ?? text.endIndex
            }
            extractInlineTargets(from: text[contentStart..<lineEnd], visit)
        }
    }

    private static func extractInlineTargets(from lineSlice: Substring, _ visit: (Substring) -> Void) {
        var start = lineSlice.startIndex
        while start < lineSlice.endIndex && isHorizontalWhitespace(lineSlice[start]) {
            start = lineSlice.index(after: start)
        }
        guard start < lineSlice.endIndex else { return }
        let boundedEnd = boundedTargetEnd(in: lineSlice, from: start)
        let remaining = lineSlice[start..<boundedEnd]
        if remaining[start] == "<", let target = angleBracketTarget(in: remaining) {
            visit(target)
            return
        }
        balancedTargets(in: remaining, visit)
    }

    private static func boundedTargetEnd(in slice: Substring, from start: Substring.Index) -> Substring.Index {
        let utf8 = slice.utf8
        guard let candidate = utf8.index(
            start,
            offsetBy: maxInlineTargetUTF8Length,
            limitedBy: slice.endIndex
        ) else {
            return slice.endIndex
        }
        var aligned = candidate
        while aligned > start, aligned.samePosition(in: slice.base) == nil {
            aligned = utf8.index(before: aligned)
        }
        return aligned
    }

    private static func angleBracketTarget(in remaining: Substring) -> Substring? {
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
                return remaining[innerStart..<cursor]
            }
            cursor = remaining.index(after: cursor)
        }
        return nil
    }

    private static func balancedTargets(in remaining: Substring, _ visit: (Substring) -> Void) {
        var cursor = remaining.startIndex
        var parenDepth = 0
        var activeQuote: Character?
        var isEscaped = false
        var previousWasWhitespace = false
        var fallbackClosers: [Substring.Index] = []

        while cursor < remaining.endIndex {
            let character = remaining[cursor]
            appendFallbackCloser(character, at: cursor, into: &fallbackClosers)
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
                previousWasWhitespace = false
            } else if character == ")" {
                if parenDepth == 0 {
                    visit(remaining[..<cursor])
                    visitTrailingUnbalancedTargets(in: remaining, after: cursor, visit)
                    return
                }
                parenDepth -= 1
                previousWasWhitespace = false
            } else {
                previousWasWhitespace = isHorizontalWhitespace(character)
            }
            cursor = remaining.index(after: cursor)
        }

        for closer in fallbackClosers {
            visit(remaining[..<closer])
        }
    }

    private static func appendFallbackCloser(
        _ character: Character,
        at index: Substring.Index,
        into fallbackClosers: inout [Substring.Index]
    ) {
        if character == ")" {
            fallbackClosers.append(index)
        }
    }

    private static func isHorizontalWhitespace(_ character: Character) -> Bool {
        character == " " || character == "\t"
    }

    private static func isQuote(_ character: Character) -> Bool {
        character == "\"" || character == "'"
    }

    private static func visitTrailingUnbalancedTargets(
        in remaining: Substring,
        after closingParen: Substring.Index,
        _ visit: (Substring) -> Void
    ) {
        var cursor = remaining.index(after: closingParen)
        while cursor < remaining.endIndex {
            let character = remaining[cursor]
            if isHorizontalWhitespace(character) {
                break
            }
            if character == ")" {
                visit(remaining[..<cursor])
            }
            cursor = remaining.index(after: cursor)
        }
    }
}

private extension MarkdownFileNames {
    static func captures(of expression: NSRegularExpression, in text: String) -> [String] {
        let source = text as NSString
        return expression.matches(in: text, range: NSRange(location: 0, length: source.length)).compactMap { match in
            (1..<match.numberOfRanges).lazy
                .map { match.range(at: $0) }
                .first { $0.location != NSNotFound }
                .map { source.substring(with: $0) }
        }
    }

    static func insertName(ofTarget target: Substring, into names: inout Set<String>) {
        let untitled = strippingLinkTitle(from: target)
        insertBasename(of: untitled, into: &names)
        if untitled != target {
            insertBasename(of: target, into: &names)
        }
    }

    static func strippingLinkTitle(from target: Substring) -> Substring {
        let scalars = target.unicodeScalars
        var end = scalars.endIndex
        while end > scalars.startIndex {
            let previous = scalars.index(before: end)
            if CharacterSet.whitespacesAndNewlines.contains(scalars[previous]) {
                end = previous
            } else {
                break
            }
        }
        guard end > scalars.startIndex else { return target }
        let lastScalar = scalars[scalars.index(before: end)]
        guard lastScalar == "\"" || lastScalar == "'" || lastScalar == ")" else {
            return target
        }
        let targetString = String(target)
        let source = targetString as NSString
        let untitled = linkTitle.stringByReplacingMatches(
            in: targetString,
            range: NSRange(location: 0, length: source.length),
            withTemplate: ""
        )
        return untitled == targetString ? target : untitled[...]
    }

    static func insertBasename(of rawPath: Substring, into names: inout Set<String>) {
        if rawPath.utf8.allSatisfy({ $0 < 0x80 })
            && !rawPath.utf8.contains(0x5C)
            && !rawPath.utf8.contains(0x25) {
            insertASCIIBasename(of: rawPath, into: &names)
            return
        }
        let path = String(rawPath).trimmingCharacters(in: CharacterSet(charactersIn: "<>").union(.whitespaces))
        let unescaped = unescapingMarkdown(path)
        let candidates = unescaped == path ? [path] : [path, unescaped]
        for candidate in candidates {
            let decoded = candidate.utf8.contains(0x25) ? (candidate.removingPercentEncoding ?? candidate) : candidate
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

    static func insertASCIIBasename(of rawPath: Substring, into names: inout Set<String>) {
        let utf8 = rawPath.utf8
        let bounds = asciiBasenameBounds(in: utf8)
        guard bounds.start < bounds.end else { return }
        let trimmed = rawPath[bounds.start..<bounds.end].lowercased()
        names.insert(trimmed)
        if let suffixStart = trimmed.utf8.firstIndex(where: { $0 == 0x3F || $0 == 0x23 }) {
            let trimmedUTF8 = trimmed.utf8
            var withoutEnd = suffixStart
            while withoutEnd > trimmedUTF8.startIndex,
                  isASCIIWhitespace(trimmedUTF8[trimmedUTF8.index(before: withoutEnd)]) {
                withoutEnd = trimmedUTF8.index(before: withoutEnd)
            }
            if withoutEnd > trimmedUTF8.startIndex {
                names.insert(String(trimmed[..<withoutEnd]))
            }
        }
    }

    static func asciiBasenameBounds(
        in utf8: Substring.UTF8View
    ) -> (start: Substring.UTF8View.Index, end: Substring.UTF8View.Index) {
        var start = utf8.startIndex
        var end = utf8.endIndex
        while start < end, isASCIIOuterDelimiter(utf8[start]) {
            start = utf8.index(after: start)
        }
        while end > start, isASCIIOuterDelimiter(utf8[utf8.index(before: end)]) {
            end = utf8.index(before: end)
        }
        while end > start, utf8[utf8.index(before: end)] == 0x2F {
            end = utf8.index(before: end)
        }
        var segmentStart = end
        while segmentStart > start {
            let previous = utf8.index(before: segmentStart)
            if utf8[previous] == 0x2F { break }
            segmentStart = previous
        }
        while segmentStart < end, isASCIIWhitespace(utf8[segmentStart]) {
            segmentStart = utf8.index(after: segmentStart)
        }
        while end > segmentStart, isASCIIWhitespace(utf8[utf8.index(before: end)]) {
            end = utf8.index(before: end)
        }
        return (segmentStart, end)
    }

    static func isASCIIOuterDelimiter(_ byte: UInt8) -> Bool {
        byte == 0x20 || byte == 0x09 || byte == 0x3C || byte == 0x3E
    }

    static func isASCIIWhitespace(_ byte: UInt8) -> Bool {
        byte == 0x20 || byte == 0x09
    }

    static func unescapingMarkdown(_ text: String) -> String {
        guard text.utf8.contains(0x5C) else { return text }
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
