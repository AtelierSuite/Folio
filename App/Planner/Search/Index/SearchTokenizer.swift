import Foundation

enum SearchTokenizer {
    static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
    }

    static func tokens(in text: String) -> Set<String> {
        var tokens = Set<String>()
        var current = String.UnicodeScalarView()
        for scalar in normalized(text).unicodeScalars {
            if CharacterSet.alphanumerics.contains(scalar) {
                current.append(scalar)
            } else if !current.isEmpty {
                tokens.insert(String(current))
                current.removeAll(keepingCapacity: true)
            }
        }
        if !current.isEmpty {
            tokens.insert(String(current))
        }
        return tokens
    }

    /// Also splits out the words and numbers written inside Chinese, Japanese or Korean text.
    static func indexTokens(in text: String) -> Set<String> {
        let tokens = tokens(in: text)
        return tokens.reduce(into: tokens) { result, token in
            guard matchesInsideWords(token) else { return }
            let runs = token.unicodeScalars.split { isUnspacedScript($0) }
            result.formUnion(runs.map { String(String.UnicodeScalarView($0)) })
        }
    }

    static func terms(in query: String) -> [String] {
        tokens(in: query).sorted()
    }

    /// Scripts written without spaces (Chinese, Japanese, Korean) end up as long runs in one token,
    /// so their terms match anywhere inside a token instead of only at the start.
    static func matchesInsideWords(_ term: String) -> Bool {
        term.unicodeScalars.contains(where: isUnspacedScript)
    }

    private static func isUnspacedScript(_ scalar: Unicode.Scalar) -> Bool {
        scalar.value >= 0x2E80 && scalar.properties.isAlphabetic
    }
}
