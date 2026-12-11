import Foundation

public struct ReferralCodeResponse: Decodable, Sendable {
    public let objectId: String
    public let code: String
    public let referrerId: String
    public let status: String
    public let createdAt: String?
    /// Clé de parrain remise une seule fois au premier code (SDK ≥ 1.4.0).
    /// Rangée automatiquement dans le Keychain par le SDK ; jamais exposée.
    let referrerKey: ReferrerKeyPayload?
}

struct ReferrerKeyPayload: Decodable, Sendable {
    let keyId: String
    let secret: String
}

struct ReferrerKeyEnvelope: Decodable, Sendable {
    let referrerKey: ReferrerKeyPayload
}

struct ReferrerLoginTokenResponse: Decodable, Sendable {
    let expiresAt: String?
    let portalUrl: String
}
