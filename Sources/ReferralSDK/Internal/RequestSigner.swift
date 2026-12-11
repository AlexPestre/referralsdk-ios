import CryptoKit
import Foundation
import Security

/// Preuves signées par la clé de parrain (mode SDK seul).
/// message = ["rkk1", action, apiKeyPublic, keyId, referrerId, ts, nonce, extra].joined("\n")
/// proof   = HMAC-SHA256(clé de signature = sha256hex(secret) en UTF-8, message), en hex.
enum RequestSigner {
    static func sha256Hex(_ s: String) -> String {
        SHA256.hash(data: Data(s.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    static func randomBase64URL(bytes: Int) -> String {
        var data = Data(count: bytes)
        let ok = data.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, bytes, $0.baseAddress!) }
        precondition(ok == errSecSuccess, "SecRandomCopyBytes failed")
        return data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    static func message(action: String, apiKeyPublic: String, keyId: String, referrerId: String,
                        ts: Int, nonce: String, extra: String = "") -> String {
        ["rkk1", action, apiKeyPublic, keyId, referrerId, String(ts), nonce, extra].joined(separator: "\n")
    }

    static func proof(secret: String, message: String) -> String {
        let key = SymmetricKey(data: Data(sha256Hex(secret).utf8))
        let mac = HMAC<SHA256>.authenticationCode(for: Data(message.utf8), using: key)
        return Data(mac).map { String(format: "%02x", $0) }.joined()
    }

    /// Paramètres signés pour une action (login, rotate).
    static func signedParams(action: String, apiKeyPublic: String, key: StoredReferrerKey,
                             referrerId: String, extra: String = "",
                             now: Date = Date()) -> [String: Any] {
        let ts = Int(now.timeIntervalSince1970)
        let nonce = randomBase64URL(bytes: 16)
        let msg = message(action: action, apiKeyPublic: apiKeyPublic, keyId: key.keyId,
                          referrerId: referrerId, ts: ts, nonce: nonce, extra: extra)
        return [
            "apiKeyPublic": apiKeyPublic,
            "referrerId":   referrerId,
            "keyId":        key.keyId,
            "ts":           ts,
            "nonce":        nonce,
            "proof":        proof(secret: key.secret, message: msg),
        ]
    }
}
