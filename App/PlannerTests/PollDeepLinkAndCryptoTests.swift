import Foundation
import Planner
import Testing

struct PollDeepLinkAndCryptoTests {
    @Test
    func roundTripsFolioPollURL() {
        let link = PollLink(id: "AbCd1234EfGh", key: "MDEyMzQ1Njc4OWFiY2RlZg")
        let url = PollDeepLink.url(for: link)
        #expect(url.absoluteString == "folio://poll/AbCd1234EfGh#MDEyMzQ1Njc4OWFiY2RlZg")
        #expect(PollDeepLink.parse(url) == link)
    }

    @Test
    func parsesWebPollURL() {
        let baseURL = URL(string: "https://poll.folio.app")!
        let link = PollLink(id: "AbCd1234EfGh", key: "MDEyMzQ1Njc4OWFiY2RlZg")
        let webURL = PollDeepLink.webURL(baseURL: baseURL, link: link)
        #expect(webURL.absoluteString == "https://poll.folio.app/p/AbCd1234EfGh#MDEyMzQ1Njc4OWFiY2RlZg")
        #expect(PollDeepLink.parse(webURL) == link)
    }

    @Test
    func rejectsPollURLWithoutKey() {
        let url = URL(string: "folio://poll/AbCd1234EfGh")!
        #expect(PollDeepLink.parse(url) == nil)
    }

    @Test
    func encryptsAndDecryptsPayload() throws {
        struct Payload: Codable, Equatable {
            let title: String
            let duration: Int
        }

        let key = PollCrypto.generateKey()
        let original = Payload(title: "チームディナー", duration: 3600)
        let ciphertext = try PollCrypto.encrypt(original, key: key)
        #expect(ciphertext.hasPrefix("v1."))

        let decrypted = try PollCrypto.decrypt(Payload.self, from: ciphertext, key: key)
        #expect(decrypted == original)

        let wrongKey = PollCrypto.generateKey()
        #expect(throws: Error.self) {
            _ = try PollCrypto.decrypt(Payload.self, from: ciphertext, key: wrongKey)
        }
    }
}
