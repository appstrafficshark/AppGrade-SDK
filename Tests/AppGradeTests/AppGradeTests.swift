import Foundation
import Testing
@testable import AppGradeSDK

// Reference values were computed independently with Python's hashlib / hmac.
struct RequestSignatureTests {

    let body = Data(#"{"info":{"device_model":"iPhone15,2"}}"#.utf8)

    func fields(appIdentifier: String = "id6800797706") -> RequestSignature.Fields {
        .init(apiKey: "agk_test",
              appIdentifier: appIdentifier,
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

    @Test func signatureWithBundleIdFallbackMatchesReference() {
        let signature = RequestSignature.signature(secret: "ags_secret", fields: fields(appIdentifier: "com.example.app"), body: body)
        #expect(signature == "00b7819be685aab455e0cd5c24fd359c13e1435b5ed3f03681c7e7dddb8ffc56")
    }

    @Test func signatureMatchesReference() {
        let signature = RequestSignature.signature(secret: "ags_secret", fields: fields(), body: body)
        #expect(signature == "793e4eeb022573dbc47007486bcbad0989b3075b7edd2d98335fabeb4d97d977")
    }

    @Test func missingFieldIsSignedAsEmptyString() {
        let signature = RequestSignature.signature(secret: "ags_secret", fields: fields(appIdentifier: ""), body: body)
        #expect(signature == "b7401a784642c950013b1f6934e46dc92eea850f9cc6cf0ee2ea9fc34989a7ab")
    }

}

struct AppStoreIdTests {

    @Test func acceptsNumberOrIdPrefix() {
        #expect(AppStoreIdProvider.normalize("6800797706") == "id6800797706")
        #expect(AppStoreIdProvider.normalize("id6800797706") == "id6800797706")
        #expect(AppStoreIdProvider.normalize(" ID6800797706 ") == "id6800797706")
    }

    @Test func rejectsNonNumericValues() {
        #expect(AppStoreIdProvider.normalize("") == nil)
        #expect(AppStoreIdProvider.normalize("id") == nil)
        #expect(AppStoreIdProvider.normalize("0") == nil)
        #expect(AppStoreIdProvider.normalize("com.example.app") == nil)
        #expect(AppStoreIdProvider.normalize("68007977٠6") == nil)
    }

    @Test func overrideWinsOverStoreKit() async {
        let defaults = UserDefaults(suiteName: "AppStoreIdTests")!
        defaults.removePersistentDomain(forName: "AppStoreIdTests")
        let provider = AppStoreIdProvider(override: "6800797706", logService: LogService(enableLogs: false), defaults: defaults, bundleId: "com.example.app")
        #expect(await provider.appIdentifier() == "id6800797706")
    }

    @Test func savedValueIsUsedWithoutStoreKit() async {
        let defaults = UserDefaults(suiteName: "AppStoreIdTests.saved")!
        defaults.set("id6800797706", forKey: StorageServiceKey.appStoreId.rawValue)
        let provider = AppStoreIdProvider(override: nil, logService: LogService(enableLogs: false), defaults: defaults, bundleId: "com.example.app")
        #expect(await provider.appIdentifier() == "id6800797706")
        defaults.removePersistentDomain(forName: "AppStoreIdTests.saved")
    }

    @Test func fallsBackToBundleIdWithoutAppStoreId() async {
        let defaults = UserDefaults(suiteName: "AppStoreIdTests.fallback")!
        defaults.removePersistentDomain(forName: "AppStoreIdTests.fallback")
        // An invalid override is ignored; StoreKit has no appID in the test environment.
        let provider = AppStoreIdProvider(override: "not-an-id", logService: LogService(enableLogs: false), defaults: defaults, bundleId: "com.example.app")
        #expect(await provider.appIdentifier() == "com.example.app")
        defaults.removePersistentDomain(forName: "AppStoreIdTests.fallback")
    }

}
