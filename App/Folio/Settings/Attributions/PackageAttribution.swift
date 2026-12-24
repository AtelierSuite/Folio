#if os(macOS)
import Foundation

struct PackageAttribution: Identifiable, Hashable {
    let name: String

    var id: String { name }

    var licenseText: String {
        guard let url = Bundle.main.url(forResource: "License-\(name)", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            return ""
        }
        return text
    }

    static let all = [
        "swift-cmark", "swift-crypto", "swift-log", "swift-markdown", "swift-sdk", "swift-system", "Yams"
    ].map(PackageAttribution.init)
}
#endif
