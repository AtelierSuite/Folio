#if os(macOS)
import Foundation
import Security

nonisolated enum MCPAccessToken {
    private static var query: [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: "com.tsubuzaki.Folio.MCPServer",
            kSecAttrAccount: "AccessToken"
        ]
    }

    static func loadOrCreate() throws -> String {
        try load() ?? create()
    }

    static func create() throws -> String {
        var generator = SystemRandomNumberGenerator()
        let token = (0..<4).map { _ in String(format: "%016llx", generator.next() as UInt64) }.joined()
        try save(token)
        return token
    }

    static func isValid(authorization header: String?, for token: String) -> Bool {
        let parts = (header ?? "").split(separator: " ", maxSplits: 1)
        guard parts.count == 2, parts[0].lowercased() == "bearer", !token.isEmpty else { return false }
        let given = Array(parts[1].utf8)
        let expected = Array(token.utf8)
        guard given.count == expected.count else { return false }
        return zip(given, expected).reduce(0) { $0 | ($1.0 ^ $1.1) } == 0
    }

    private static func load() throws -> String? {
        var result: CFTypeRef?
        let status = perform(retryingOn: [errSecMissingEntitlement, errSecItemNotFound]) { query in
            let search = query.merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { _, new in new }
            return SecItemCopyMatching(search as CFDictionary, &result)
        }
        guard status != errSecItemNotFound else { return nil }
        guard status == errSecSuccess else { throw failure(status) }
        return (result as? Data).flatMap { String(data: $0, encoding: .utf8) }.flatMap { $0.isEmpty ? nil : $0 }
    }

    private static func save(_ token: String) throws {
        let value: [CFString: Any] = [kSecValueData: Data(token.utf8)]
        let status = perform(retryingOn: [errSecMissingEntitlement]) { query in
            let updated = SecItemUpdate(query as CFDictionary, value as CFDictionary)
            guard updated == errSecItemNotFound else { return updated }
            let item = query.merging(value) { _, new in new }
                .merging([kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]) { _, new in new }
            return SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw failure(status) }
    }

    /// Builds without a provisioning profile can't use the data protection keychain, so they keep the token in
    /// the login keychain.
    private static func perform(
        retryingOn statuses: Set<OSStatus>, _ operation: ([CFString: Any]) -> OSStatus
    ) -> OSStatus {
        let status = operation(query.merging([kSecUseDataProtectionKeychain: true]) { _, new in new })
        return statuses.contains(status) ? operation(query) : status
    }

    private static func failure(_ status: OSStatus) -> any Error {
        let message = SecCopyErrorMessageString(status, nil) as String? ?? "\(status)"
        return NSError(
            domain: NSOSStatusErrorDomain, code: Int(status), userInfo: [NSLocalizedDescriptionKey: message]
        )
    }
}
#endif
