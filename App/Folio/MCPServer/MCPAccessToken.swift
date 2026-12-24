#if os(macOS)
import Foundation
import Security

nonisolated enum MCPAccessToken {
    private static var query: [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: "com.tsubuzaki.Folio.MCPServer",
            kSecAttrAccount: "AccessToken",
            kSecUseDataProtectionKeychain: true
        ]
    }

    /// Without a keychain, as in unsigned builds, the token only lasts until Folio quits.
    static func loadOrCreate() -> String {
        load() ?? create()
    }

    static func create() -> String {
        var generator = SystemRandomNumberGenerator()
        let token = (0..<4).map { _ in String(format: "%016llx", generator.next() as UInt64) }.joined()
        save(token)
        return token
    }

    static func isValid(authorization header: String?, for token: String) -> Bool {
        guard let header else { return false }
        let given = Array(header.utf8)
        let expected = Array("Bearer \(token)".utf8)
        guard given.count == expected.count else { return false }
        return zip(given, expected).reduce(0) { $0 | ($1.0 ^ $1.1) } == 0
    }

    private static func load() -> String? {
        let search = query.merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { _, new in new }
        var result: CFTypeRef?
        guard SecItemCopyMatching(search as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data, !data.isEmpty else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func save(_ token: String) {
        let value: [CFString: Any] = [kSecValueData: Data(token.utf8)]
        guard SecItemUpdate(query as CFDictionary, value as CFDictionary) == errSecItemNotFound else { return }
        let item = query.merging(value) { _, new in new }
            .merging([kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]) { _, new in new }
        SecItemAdd(item as CFDictionary, nil)
    }
}
#endif
