import Foundation
import Testing
@testable import AppGradeSDK

// Reference values were computed independently with Python's hashlib / hmac.
struct RequestSignatureTests {

    let body = Data(#"{"info":{"device_model":"iPhone15,2"}}"#.utf8)

    func fields(bundleId: String = "com.example.app") -> RequestSignature.Fields {
        .init(apiKey: "agk_test",
              bundleId: bundleId,
              sdkVersion: "1.1.0",
              signTimestamp: "1764252000",
              eventId: "3f2a1c9e-8b7d-4e6f-9a1b-2c3d4e5f6a7b",
              userId: "A1B2C3D4-0000-1111-2222-333344445555",
              sessionId: "S1-SESSION",
              eventName: "launch_app",
              createdAt: "1764251990.5")
    }

    @Test func bodyHashIsLowercaseHexSHA256() {
        #expect(RequestSignature.bodyHash(body) == "b7028504af1d4985fae87d84341a8abaf0db5428dac48693c058ac76ba61843b")
    }

    @Test func stringToSignHasElevenLinesWithoutTrailingNewline() {
        let message = RequestSignature.stringToSign(fields(), bodyHash: "hash")
        let lines = message.components(separatedBy: "\n")
        #expect(lines.count == 11)
        #expect(lines.first == "v1")
        #expect(lines.last == "hash")
        #expect(!message.hasSuffix("\n"))
    }

    @Test func signatureMatchesReference() {
        let signature = RequestSignature.signature(secret: "ags_secret", fields: fields(), body: body)
        #expect(signature == "00b7819be685aab455e0cd5c24fd359c13e1435b5ed3f03681c7e7dddb8ffc56")
    }

    @Test func missingFieldIsSignedAsEmptyString() {
        let signature = RequestSignature.signature(secret: "ags_secret", fields: fields(bundleId: ""), body: body)
        #expect(signature == "b7401a784642c950013b1f6934e46dc92eea850f9cc6cf0ee2ea9fc34989a7ab")
    }

}
