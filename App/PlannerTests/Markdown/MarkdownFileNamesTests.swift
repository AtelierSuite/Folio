import Foundation
@testable import Planner
import Testing

struct MarkdownFileNamesTests {
    @Test(arguments: [
        ("![photo (1)](assets/photo%20(1).png)", "photo (1).png"),
        ("![photo (1)](assets/photo%20%281%29.png)", "photo (1).png"),
        ("![photo (1)](<assets/photo (1).png>)", "photo (1).png"),
        ("![photo (1)](assets/photo (1).png)", "photo (1).png"),
        ("![](assets/photo%20(1).png \"Holiday (May)\")", "photo (1).png"),
        ("See [report (final)](assets/report%20(final).pdf) (new).", "report (final).pdf"),
        ("![plan [2]](assets/plan%20%5B2%5D.png)", "plan [2].png"),
        ("![plan [2]](assets/plan [2].png)", "plan [2].png"),
        ("![[plan [2].png]]", "plan [2].png"),
        ("![[photo (1).png|300]]", "photo (1).png"),
        ("<img src=\"assets/photo%20(1).png\">", "photo (1).png"),
        ("![a](assets/a%20(1).png) ![b](assets/b%20[1]%20(2).png)", "b [1] (2).png"),
        ("![Map][map]\n\n[map]: assets/map%20(1).png \"Map\"", "map (1).png"),
        ("![Photo](assets/Photo.PNG)", "photo.png"),
        ("![](assets/plan[2](final).png)", "plan[2](final).png"),
        ("![](assets/plan%5B2%5D%28final%29.png)", "plan[2](final).png"),
        ("![plan [2](final)](assets/plan[2](final).png)", "plan[2](final).png"),
        ("![](assets/plan[2](final).png 'Title')", "plan[2](final).png"),
        ("![](assets/plan[2](final).png \"Smile :)\")", "plan[2](final).png"),
        ("![](assets/plan[2](final).png (Title))", "plan[2](final).png"),
        ("![](<assets/plan[2](final).png> 'Title')", "plan[2](final).png"),
        ("![](assets/a((1))[2].png)", "a((1))[2].png"),
        ("![](assets/plan\\[2\\]\\(final\\).png)", "plan[2](final).png"),
        ("![a](assets/a(1).png) ![b](assets/plan[2](final).png)", "plan[2](final).png"),
        ("![smile](assets/a(b.png)", "a(b.png"),
        ("![](assets/a)b.png)", "a)b.png"),
        ("![](assets/a(b.png \"1) 2) 3) 4) 5) 6) 7) 8) 9)\")", "a(b.png"),
        ("![](assets/a(1)(2)(3)(4)(5)(6)(7)(8)(9)(.png)", "a(1)(2)(3)(4)(5)(6)(7)(8)(9)(.png"),
        ("![](assets/a))))))))))b.png)", "a))))))))))b.png"),
        ("[plan [2]]: assets/plan[2](final).png 'Title'", "plan[2](final).png"),
        ("<img src=\"assets/kid's [2](final).png\">", "kid's [2](final).png")
    ])
    func findsTheFileName(text: String, expected: String) {
        #expect(MarkdownFileNames.names(in: text).contains(expected))
    }

    @Test
    func findsFileNamesWithDeepParenthesesAndLongEncodedPaths() {
        let deepOpening = String(repeating: "(", count: 33) + "a.png"
        #expect(MarkdownFileNames.names(in: "![](assets/\(deepOpening))").contains(deepOpening))

        let deepNested = String(repeating: "(", count: 33) + "a" + String(repeating: ")", count: 33) + ".png"
        #expect(MarkdownFileNames.names(in: "![](assets/\(deepNested))").contains(deepNested))

        let longEncodedTarget = String(repeating: "%28", count: 250) + "a.png"
        let longDecodedName = String(repeating: "(", count: 250) + "a.png"
        #expect(MarkdownFileNames.names(in: "![](assets/\(longEncodedTarget))").contains(longDecodedName))
    }

    @Test
    func limitsFallbackTargetsOnLongLineWithUnclosedLinks() {
        let repetitions = 400
        let line = String(repeating: "see [a](b (c [d](e.png) ", count: repetitions)
            + "![](assets/plan[2](final).png)"

        let targets = MarkdownFileNames.inlineLinkTargets(in: line)
        #expect(targets.count <= repetitions * 50)
        #expect(targets.allSatisfy { $0.utf8.count <= MarkdownFileNames.maxInlineTargetUTF8Length })

        let names = MarkdownFileNames.names(in: line)
        #expect(names.contains("e.png"))
        #expect(names.contains("plan[2](final).png"))
    }

    @Test
    func limitsTrailingUnbalancedTargets() {
        let text = "![](assets/a)b.png" + String(repeating: ")", count: 2_000)

        let targets = MarkdownFileNames.inlineLinkTargets(in: text)
        #expect(targets.count <= MarkdownFileNames.maxInlineTargetUTF8Length)
        #expect(targets.allSatisfy { $0.utf8.count <= MarkdownFileNames.maxInlineTargetUTF8Length })
        #expect(MarkdownFileNames.names(in: text).contains("a)b.png"))
    }

    @Test
    func shortRandomLinesMissNothingComparedToUnboundedScanner() {
        var generator = SeededGenerator(state: 0x5EED_F010)
        let tokens = [
            "![](", "[", "](", "(", ")", "<", ">", "\"", "'", "\\", " ", "\t",
            "/", "assets/", "a", "b", ".png", "%20", "%28", "%29", "%2F", "?", "#", "写", "\u{0301}"
        ]

        for _ in 0..<500 {
            let tokenCount = Int(generator.next() % 35) + 1
            var line = ""
            for _ in 0..<tokenCount {
                line += tokens[Int(generator.next() % UInt64(tokens.count))]
            }
            guard line.utf8.count <= MarkdownFileNames.maxInlineTargetUTF8Length else { continue }

            let expectedTargets = Set(unboundedInlineLinkTargets(in: line))
            let actualTargets = Set(MarkdownFileNames.inlineLinkTargets(in: line))
            #expect(expectedTargets.isSubset(of: actualTargets))

            let expectedNames = unboundedNames(fromTargets: expectedTargets)
            let actualNames = MarkdownFileNames.names(in: line)
            #expect(expectedNames.isSubset(of: actualNames))
        }
    }
}

private struct SeededGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state
    }
}

private extension MarkdownFileNamesTests {
    private static let referenceLinkTitle = MarkdownHighlighter.expression(
        #"\s+(?:"[^"\n]*"|'[^'\n]*'|\([^)\n]*\))\s*$"#
    )
    private static let referencePunctuation = CharacterSet(
        charactersIn: ##"!"#$%&'()*+,-./:;<=>?@[\]^_`{|}~"##
    )

    func unboundedNames(fromTargets targets: Set<String>) -> Set<String> {
        var names = Set<String>()
        for target in targets {
            let source = target as NSString
            let untitled = Self.referenceLinkTitle.stringByReplacingMatches(
                in: target,
                range: NSRange(location: 0, length: source.length),
                withTemplate: ""
            )
            insertReferenceBasename(of: untitled, into: &names)
            if untitled != target {
                insertReferenceBasename(of: target, into: &names)
            }
        }
        return names
    }

    func insertReferenceBasename(of rawPath: String, into names: inout Set<String>) {
        let path = rawPath.trimmingCharacters(in: CharacterSet(charactersIn: "<>").union(.whitespaces))
        let unescaped = referenceUnescapingMarkdown(path)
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

    func referenceUnescapingMarkdown(_ text: String) -> String {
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
               Self.referencePunctuation.contains(scalar) {
                result.append(text[next])
                cursor = text.index(after: next)
            } else {
                result.append(text[cursor])
                cursor = next
            }
        }
        return result
    }
    func unboundedInlineLinkTargets(in text: String) -> [String] {
        var targets: [String] = []
        var searchStart = text.startIndex
        while let marker = text.range(of: "](", range: searchStart..<text.endIndex) {
            let contentStart = marker.upperBound
            searchStart = contentStart
            let lineEnd = text[contentStart...].firstIndex(of: "\n") ?? text.endIndex
            targets.append(contentsOf: unboundedExtractInlineTargets(from: text[contentStart..<lineEnd]))
        }
        return targets
    }

    func unboundedExtractInlineTargets(from lineSlice: Substring) -> [String] {
        var start = lineSlice.startIndex
        while start < lineSlice.endIndex && (lineSlice[start] == " " || lineSlice[start] == "\t") {
            start = lineSlice.index(after: start)
        }
        guard start < lineSlice.endIndex else { return [] }
        let remaining = lineSlice[start...]
        if remaining[start] == "<", let target = unboundedAngleBracketTarget(in: remaining) {
            return [target]
        }
        return unboundedBalancedTargets(in: remaining)
    }

    func unboundedAngleBracketTarget(in remaining: Substring) -> String? {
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

    func unboundedBalancedTargets(in remaining: Substring) -> [String] {
        var cursor = remaining.startIndex
        var parenDepth = 0
        var activeQuote: Character?
        var isEscaped = false
        var previousWasWhitespace = false

        while cursor < remaining.endIndex {
            let character = remaining[cursor]
            if isEscaped {
                isEscaped = false
                previousWasWhitespace = false
            } else if character == "\\" {
                isEscaped = true
                previousWasWhitespace = false
            } else if let quote = activeQuote {
                if character == quote { activeQuote = nil }
                previousWasWhitespace = false
            } else if (character == "\"" || character == "'") && previousWasWhitespace {
                activeQuote = character
                previousWasWhitespace = false
            } else if character == "(" {
                parenDepth += 1
                previousWasWhitespace = false
            } else if character == ")" {
                if parenDepth == 0 {
                    var targets = [String(remaining[..<cursor])]
                    targets.append(contentsOf: unboundedTrailingTargets(in: remaining, after: cursor))
                    return targets
                }
                parenDepth -= 1
                previousWasWhitespace = false
            } else {
                previousWasWhitespace = character == " " || character == "\t"
            }
            cursor = remaining.index(after: cursor)
        }

        return remaining.indices
            .filter { remaining[$0] == ")" }
            .map { String(remaining[..<$0]) }
    }

    func unboundedTrailingTargets(in remaining: Substring, after closingParen: Substring.Index) -> [String] {
        var targets: [String] = []
        var cursor = remaining.index(after: closingParen)
        while cursor < remaining.endIndex {
            let character = remaining[cursor]
            if character == " " || character == "\t" {
                break
            }
            if character == ")" {
                targets.append(String(remaining[..<cursor]))
            }
            cursor = remaining.index(after: cursor)
        }
        return targets
    }
}
