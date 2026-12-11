
import Foundation
import CryptoKit

/// HMAC-SHA256 request signature, version `v1`.
///
/// The string to sign is 11 lines joined with `\n` (no trailing newline):
/// `v1`, api_key, bundle_id (the App Store ID `id6800797706`, or the bundle identifier), sdk_version, sign_timestamp, event_id, user_id, session_id,
/// event_name, created_at, hex(sha256(body)).
/// Every value is exactly the string sent in the matching header; a missing value is an empty string.
enum RequestSignature {

    static let version = "v1"

    struct Fields {
        let apiKey: String
        /// Sent in the `bundle_id` header: the App Store ID or the bundle identifier.
        let appIdentifier: String
        let sdkVersion: String
        let signTimestamp: String
        let eventId: String
        let userId: String
        let sessionId: String
        let eventName: String
        let createdAt: String
    }

    /// SHA-256 of the exact body bytes, lowercase hex.
    static func bodyHash(_ body: Data) -> String {
        return hex(SHA256.hash(data: body))
    }

    static func stringToSign(_ fields: Fields, bodyHash: String) -> String {
        return [version,
                fields.apiKey,
                fields.appIdentifier,
                fields.sdkVersion,
                fields.signTimestamp,
                fields.eventId,
                fields.userId,
                fields.sessionId,
                fields.eventName,
                fields.createdAt,
                bodyHash].joined(separator: "\n")
    }

    /// `hex(HMAC-SHA256(key, message))`, 64 lowercase characters.
    /// The key is the UTF-8 bytes of the whole secret string, `ags_` prefix included.
    static func sign(secret: String, message: String) -> String {
        let key = SymmetricKey(data: Data(secret.utf8))
        let mac = HMAC<SHA256>.authenticationCode(for: Data(message.utf8), using: key)
        return hex(mac)
    }

    static func signature(secret: String, fields: Fields, body: Data) -> String {
        return sign(secret: secret, message: stringToSign(fields, bodyHash: bodyHash(body)))
    }

    private static func hex<D: Sequence>(_ bytes: D) -> String where D.Element == UInt8 {
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

}
