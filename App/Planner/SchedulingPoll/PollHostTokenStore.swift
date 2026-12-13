import Foundation
import Security

public enum PollHostTokenStore {
    private static let service = "com.tsubuzaki.Folio.SchedulingPoll.HostToken"

    public static func save(_ token: String, forPollID pollID: String) {
        guard let data = token.data(using: .utf8) else { return }
        if !upsert(data, forPollID: pollID, synchronizable: true) {
            _ = upsert(data, forPollID: pollID, synchronizable: false)
        }
    }

    public static func token(forPollID pollID: String) -> String? {
        if let synced = fetch(forPollID: pollID, synchronizable: true) {
            return synced
        }
        return fetch(forPollID: pollID, synchronizable: false)
    }

    public static func delete(forPollID pollID: String) {
        remove(forPollID: pollID, synchronizable: true)
        remove(forPollID: pollID, synchronizable: false)
    }

    private static func upsert(_ data: Data, forPollID pollID: String, synchronizable: Bool) -> Bool {
        let query = baseQuery(forPollID: pollID, synchronizable: synchronizable)
        let attributes: [String: Any] = [kSecValueData as String: data]
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess {
            return true
        }
        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
    }

    private static func fetch(forPollID pollID: String, synchronizable: Bool) -> String? {
        var query = baseQuery(forPollID: pollID, synchronizable: synchronizable)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    private static func remove(forPollID pollID: String, synchronizable: Bool) {
        let query = baseQuery(forPollID: pollID, synchronizable: synchronizable)
        SecItemDelete(query as CFDictionary)
    }

    private static func baseQuery(forPollID pollID: String, synchronizable: Bool) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: pollID
        ]
        if synchronizable {
            query[kSecAttrSynchronizable as String] = kCFBooleanTrue
        }
        return query
    }
}
