import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Erreurs propres à l'espace parrain (mode SDK seul).
public enum ReferrerSpaceError: Error, LocalizedError, Equatable {
    /// Aucune clé de parrain sur cet appareil pour ce referrerId.
    /// Pour un parrain créé avant 1.4.0 : `claimReferrerKey(referrerId:code:)`.
    case referrerKeyMissing
    /// Le serveur a refusé la clé (révoquée, autre appareil, horloge décalée…).
    case referrerKeyRefused
    case invalidPortalURL

    public var errorDescription: String? {
        switch self {
        case .referrerKeyMissing: return "No referrer key on this device."
        case .referrerKeyRefused: return "The referrer key was refused."
        case .invalidPortalURL:   return "Invalid referrer portal URL."
        }
    }
}

extension ReferralSDK {
    /// Version du SDK.
    public static let sdkVersion = "1.4.0"

    /// Empreinte de l'appareil envoyée au premier code (sha256 de l'identifiant Keychain).
    static var deviceIdHash: String { RequestSigner.sha256Hex(KeychainDeviceID.value) }

    func storeReferrerKeyIfAny(_ response: ReferralCodeResponse) {
        guard let k = response.referrerKey else { return }
        ReferrerKeyStore.save(StoredReferrerKey(keyId: k.keyId, secret: k.secret),
                              apiKeyPublic: configuration.apiKeyPublic, referrerId: response.referrerId)
    }

    /// Cet appareil détient-il la clé de parrain de ce referrerId ?
    public func hasReferrerKey(referrerId: String) -> Bool {
        ReferrerKeyStore.load(apiKeyPublic: configuration.apiKeyPublic, referrerId: referrerId) != nil
    }

    /// URL à usage unique (5 min) de l'espace parrain, signée par la clé de parrain.
    /// Le jeton `t` est tiré sur l'appareil ; seul sha256(t) part au serveur.
    public func referrerSpaceURL(referrerId: String, displayName: String? = nil,
                                 locale: String? = Locale.current.language.languageCode?.identifier) async throws -> URL {
        guard let key = ReferrerKeyStore.load(apiKeyPublic: configuration.apiKeyPublic, referrerId: referrerId) else {
            throw ReferrerSpaceError.referrerKeyMissing
        }
        let t = RequestSigner.randomBase64URL(bytes: 32)
        let tokenHash = RequestSigner.sha256Hex(t)
        var params = RequestSigner.signedParams(action: "login", apiKeyPublic: configuration.apiKeyPublic,
                                                key: key, referrerId: referrerId, extra: tokenHash)
        params["tokenHash"] = tokenHash
        if let displayName { params["displayName"] = displayName }
        if let locale { params["locale"] = locale }
        let res: ReferrerLoginTokenResponse
        do {
            res = try await apiClient.call(function: "createReferrerLoginTokenWithKey", payload: params)
        } catch ReferralSDKError.serverError(let m) where m.contains("key_refused") {
            throw ReferrerSpaceError.referrerKeyRefused
        }
        guard res.portalUrl.hasPrefix("https://") || res.portalUrl.hasPrefix("http://"),
              let url = URL(string: res.portalUrl + t) else {
            throw ReferrerSpaceError.invalidPortalURL
        }
        return url
    }

    #if canImport(UIKit) && !os(watchOS)
    /// Ouvre l'espace parrain dans le navigateur.
    @MainActor
    public func openReferrerSpace(referrerId: String, displayName: String? = nil) async throws {
        let url = try await referrerSpaceURL(referrerId: referrerId, displayName: displayName)
        await UIApplication.shared.open(url)
    }
    #endif

    /// Compteurs du parrain (aucun montant), signés par la clé de parrain : utilisable sans back-end.
    public func referrerStats(referrerId: String) async throws -> ReferrerStats {
        guard let key = ReferrerKeyStore.load(apiKeyPublic: configuration.apiKeyPublic, referrerId: referrerId) else {
            throw ReferrerSpaceError.referrerKeyMissing
        }
        let params = RequestSigner.signedParams(action: "stats", apiKeyPublic: configuration.apiKeyPublic,
                                                key: key, referrerId: referrerId)
        do {
            return try await apiClient.call(function: "getReferrerStatsWithKey", payload: params)
        } catch ReferralSDKError.serverError(let m) where m.contains("key_refused") {
            throw ReferrerSpaceError.referrerKeyRefused
        }
    }

    /// Rattrapage d'un parrain créé avant 1.4.0 (aucune clé jamais émise) :
    /// prouve la possession du code et range la clé. Une seule fois par parrain,
    /// seulement pendant la fenêtre ouverte par ReferralSDK.
    public func claimReferrerKey(referrerId: String, code: String) async throws {
        let params: [String: Any] = [
            "apiKeyPublic": configuration.apiKeyPublic,
            "referrerId":   referrerId,
            "code":         code,
            "deviceIdHash": Self.deviceIdHash,
        ]
        let res: ReferrerKeyEnvelope = try await apiClient.call(function: "claimReferrerKey", payload: params)
        ReferrerKeyStore.save(StoredReferrerKey(keyId: res.referrerKey.keyId, secret: res.referrerKey.secret),
                              apiKeyPublic: configuration.apiKeyPublic, referrerId: referrerId)
    }

    /// Remplace la clé de parrain de cet appareil (l'ancienne est révoquée).
    public func rotateReferrerKey(referrerId: String) async throws {
        guard let key = ReferrerKeyStore.load(apiKeyPublic: configuration.apiKeyPublic, referrerId: referrerId) else {
            throw ReferrerSpaceError.referrerKeyMissing
        }
        let params = RequestSigner.signedParams(action: "rotate", apiKeyPublic: configuration.apiKeyPublic,
                                                key: key, referrerId: referrerId)
        let res: ReferrerKeyEnvelope = try await apiClient.call(function: "rotateReferrerKey", payload: params)
        ReferrerKeyStore.save(StoredReferrerKey(keyId: res.referrerKey.keyId, secret: res.referrerKey.secret),
                              apiKeyPublic: configuration.apiKeyPublic, referrerId: referrerId)
    }
}
