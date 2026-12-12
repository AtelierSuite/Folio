import CryptoKit
import Foundation

public enum PollCryptoError: Error, Sendable {
    case invalidKey
    case invalidCiphertext
}

public enum PollCrypto {
    private static let versionPrefix = "v1."

    public static func generateKey() -> String {
        randomBase64URL(byteCount: 16)
    }

    public static func generateToken() -> String {
        randomBase64URL(byteCount: 24)
    }

    public static func encrypt<Value: Encodable>(_ value: Value, key: String) throws -> String {
        let symmetricKey = try symmetricKey(from: key)
        let plaintext = try JSONEncoder().encode(value)
        let sealedBox = try AES.GCM.seal(plaintext, using: symmetricKey)
        guard let combined = sealedBox.combined else {
            throw PollCryptoError.invalidCiphertext
        }
        return versionPrefix + base64URLEncode(combined)
    }

    public static func decrypt<Value: Decodable>(
        _ type: Value.Type,
        from ciphertext: String,
        key: String
    ) throws -> Value {
        guard ciphertext.hasPrefix(versionPrefix) else {
            throw PollCryptoError.invalidCiphertext
        }
        let encoded = String(ciphertext.dropFirst(versionPrefix.count))
        guard let combined = base64URLDecode(encoded) else {
            throw PollCryptoError.invalidCiphertext
        }
        let symmetricKey = try symmetricKey(from: key)
        let sealedBox = try AES.GCM.SealedBox(combined: combined)
        let plaintext = try AES.GCM.open(sealedBox, using: symmetricKey)
        return try JSONDecoder().decode(type, from: plaintext)
    }

    private static func symmetricKey(from base64URL: String) throws -> SymmetricKey {
        guard let raw = base64URLDecode(base64URL), raw.count == 16 || raw.count == 32 else {
            throw PollCryptoError.invalidKey
        }
        return SymmetricKey(data: raw)
    }

    private static func randomBase64URL(byteCount: Int) -> String {
        var bytes = [UInt8](repeating: 0, count: byteCount)
        for index in bytes.indices {
            bytes[index] = UInt8.random(in: 0...255)
        }
        return base64URLEncode(Data(bytes))
    }

    private static func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func base64URLDecode(_ string: String) -> Data? {
        var base64 = string
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = base64.count % 4
        if remainder != 0 {
            base64 += String(repeating: "=", count: 4 - remainder)
        }
        return Data(base64Encoded: base64)
    }
}
