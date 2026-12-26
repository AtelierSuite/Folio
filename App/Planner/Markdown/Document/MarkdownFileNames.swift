import Foundation

/// Every file name a note could be pointing at, percent-decoded and lowercased: link targets, `![[wiki embeds]]`,
/// HTML `src` attributes and any other token that looks like a file name. It deliberately finds more than it
/// needs, so cleanup never removes a file a note uses.
public enum MarkdownFileNames {
    private static let fileToken = MarkdownHighlighter.expression(#"[^/\\\s()\[\]|"'<>=]+\.[A-Za-z0-9]{2,5}"#)
    private static let linkTargetStart = MarkdownHighlighter.expression(
        #"(?m)\]\(([^\n]*?)(?=\]\(|\n|\z)|^[ \t]*\[[^\]\n]+\]:[ \t]*([^\n]+)"#
    )
    private static let delimitedTarget = MarkdownHighlighter.expression(
        #"\[\[((?:[^\]|#\n]|\](?!\]))+)|src\s*=\s*["']([^"'\n]+)["']"#
    )
    private static let linkTitle = MarkdownHighlighter.expression(#"\s+"[^"\n]*"\s*$"#)

    public static func names(in text: String) -> Set<String> {
        var names = Set<String>()
        for target in captures(of: delimitedTarget, in: text) {
            insertName(ofTarget: target, into: &names)
        }
        for target in captures(of: linkTargetStart, in: text) {
            insertName(ofTarget: target, into: &names)
            for index in target.indices where target[index] == ")" {
                insertName(ofTarget: String(target[..<index]), into: &names)
            }
        }
        for candidate in [text, text.removingPercentEncoding ?? text] {
            let nsCandidate = candidate as NSString
            for match in fileToken.matches(in: candidate, range: NSRange(location: 0, length: nsCandidate.length)) {
                names.insert(nsCandidate.substring(with: match.range).lowercased())
            }
        }
        return names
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
        let path = untitled.trimmingCharacters(in: CharacterSet(charactersIn: "<>").union(.whitespaces))
        let decoded = path.removingPercentEncoding ?? path
        guard let name = decoded.split(separator: "/").last else { return }
        names.insert(name.trimmingCharacters(in: .whitespaces).lowercased())
    }
}
