import Foundation

/// Erreurs retournées par le SDK
public enum ReferralSDKError: Error, LocalizedError {
    case notConfigured
    case invalidURL
    case networkError(String)
    case serverError(String)
    case httpError(Int)

    public var errorDescription: String? {
        switch self {
        case .notConfigured:       return "ReferralSDK not configured. Call ReferralSDK.configure() first."
        case .invalidURL:          return "Invalid server URL."
        case .networkError(let m): return "Network error: \(m)"
        case .serverError(let m):  return "Server error: \(m)"
        case .httpError(let c):    return "HTTP error \(c)"
        }
    }
}

/// Client principal ReferralSDK
public final class ReferralSDK: @unchecked Sendable {

    // MARK: - Shared instance
    public static var shared: ReferralSDK?

    /// Nom de l'attribut d'abonné RevenueCat à renseigner avec le `refereeId`
    /// utilisé lors de `redeemReferralCode`, pour que le webhook RevenueCat
    /// attribue chaque vente (achat et renouvellement) au bon parrain.
    /// Exemple : `Purchases.shared.attribution.setAttributes([ReferralSDK.revenueCatReferralAttribute: refereeId])`
    public static let revenueCatReferralAttribute = "referralUserId"

    // MARK: - Configuration
    public struct Configuration: Sendable {
        public let apiKeyPublic: String
        public let hmacSecret: String
        /// URL du proxy API (défaut : https://api.referralsdk.com)
        /// Ne modifiez pas sauf pour les tests en local.
        public let serverURL: String

        public init(
            apiKeyPublic: String,
            hmacSecret: String,
            serverURL: String = "https://api.referralsdk.com"
        ) {
            self.apiKeyPublic = apiKeyPublic
            self.hmacSecret   = hmacSecret
            self.serverURL    = serverURL
        }
    }

    let config: Configuration
    let apiClient: APIClient
    var configuration: Configuration { config }

    // MARK: - Init
    private init(config: Configuration) {
        self.config = config
        self.apiClient = APIClient(serverURL: config.serverURL)
    }

    /// Configure le SDK. A appeler une fois au démarrage de l'app (AppDelegate ou @main).
    @discardableResult
    public static func configure(_ configuration: Configuration) -> ReferralSDK {
        let sdk = ReferralSDK(config: configuration)
        shared = sdk
        return sdk
    }

    // MARK: - Private helpers

    private func buildPayload(bodyJSON: String, extra: [String: Any] = [:]) -> [String: Any] {
        let (signature, timestamp) = HMACHelper.sign(bodyJSON: bodyJSON, hmacSecret: config.hmacSecret)
        var payload: [String: Any] = [
            "apiKeyPublic": config.apiKeyPublic,
            "signature":    signature,
            "timestamp":    timestamp,
        ]
        if let bodyDict = (try? JSONSerialization.jsonObject(with: Data(bodyJSON.utf8))) as? [String: Any] {
            payload.merge(bodyDict) { _, new in new }
        }
        payload.merge(extra) { _, new in new }
        return payload
    }

    private func mergeMetadata(_ metadata: [String: Any]?, purchase: PurchaseAttribution) -> [String: Any] {
        var merged = metadata ?? [:]
        merged.merge(purchase.metadata) { _, new in new }
        return merged
    }

    // MARK: - Public API

    /// Génère (ou retourne) le code de parrainage d'un utilisateur.
    /// - Parameters:
    ///   - referrerId: Identifiant opaque du parrain (votre user ID)
    ///   - programId: ObjectId Parse du programme de parrainage
    ///   - customCode: Code personnalisé optionnel (ex: "ALEX25")
    public func generateReferralCode(
        referrerId: String,
        programId: String,
        customCode: String? = nil
    ) async throws -> ReferralCodeResponse {
        let bodyJSON = JSONBuilder.generateCode(referrerId: referrerId, programId: programId, customCode: customCode)
        // deviceIdHash hors signature HMAC : au premier code, le serveur remet la clé de parrain.
        let payload  = buildPayload(bodyJSON: bodyJSON, extra: ["deviceIdHash": Self.deviceIdHash])
        let response: ReferralCodeResponse = try await apiClient.call(function: "generateReferralCode", payload: payload)
        storeReferrerKeyIfAny(response)
        return response
    }

    /// Génère (ou retourne) le code de parrainage d'un utilisateur avec la clé publique du programme.
    /// - Parameters:
    ///   - referrerId: Identifiant opaque du parrain (votre user ID)
    ///   - programKey: Clé publique du programme (prk_...)
    ///   - customCode: Code personnalisé optionnel (ex: "ALEX25")
    public func generateReferralCode(
        referrerId: String,
        programKey: String,
        customCode: String? = nil
    ) async throws -> ReferralCodeResponse {
        let bodyJSON = JSONBuilder.generateCode(referrerId: referrerId, programKey: programKey, customCode: customCode)
        // deviceIdHash hors signature HMAC : au premier code, le serveur remet la clé de parrain.
        let payload  = buildPayload(bodyJSON: bodyJSON, extra: ["deviceIdHash": Self.deviceIdHash])
        let response: ReferralCodeResponse = try await apiClient.call(function: "generateReferralCode", payload: payload)
        storeReferrerKeyIfAny(response)
        return response
    }

    /// Valide un code de parrainage saisi par un nouvel utilisateur.
    /// - Parameters:
    ///   - code: Code saisi ou extrait d'un lien deep link
    ///   - refereeId: Identifiant opaque du nouvel utilisateur
    ///   - deviceId: Identifiant stable de l'appareil (automatique si nil)
    public func redeemReferralCode(
        code: String,
        refereeId: String,
        deviceId: String? = nil
    ) async throws -> RedeemResponse {
        let resolvedDeviceId = deviceId ?? KeychainDeviceID.value
        let bodyJSON = JSONBuilder.redeemCode(code: code, refereeId: refereeId, deviceId: resolvedDeviceId)
        let payload  = buildPayload(bodyJSON: bodyJSON)
        return try await apiClient.call(function: "redeemReferralCode", payload: payload)
    }

    /// Valide un code après un achat StoreKit éligible.
    /// Retourne nil sans appel réseau pour les restaurations, current entitlements et partages familiaux.
    public func redeemReferralCodeForPurchase(
        code: String,
        refereeId: String,
        purchase: PurchaseAttribution,
        deviceId: String? = nil
    ) async throws -> RedeemResponse? {
        guard purchase.shouldCreateReferral else { return nil }
        return try await redeemReferralCode(code: code, refereeId: refereeId, deviceId: deviceId)
    }

    /// Valide un code de parrainage pour un programme précis.
    /// - Parameters:
    ///   - code: Code saisi ou extrait d'un lien deep link
    ///   - refereeId: Identifiant opaque du nouvel utilisateur
    ///   - programId: ObjectId Parse du programme
    ///   - deviceId: Identifiant stable de l'appareil (automatique si nil)
    public func redeemReferralCode(
        code: String,
        refereeId: String,
        programId: String,
        deviceId: String? = nil
    ) async throws -> RedeemResponse {
        let resolvedDeviceId = deviceId ?? KeychainDeviceID.value
        let bodyJSON = JSONBuilder.redeemCode(code: code, refereeId: refereeId, deviceId: resolvedDeviceId, programId: programId)
        let payload  = buildPayload(bodyJSON: bodyJSON)
        return try await apiClient.call(function: "redeemReferralCode", payload: payload)
    }

    /// Valide un code après un achat StoreKit éligible pour un programme précis.
    /// Retourne nil sans appel réseau pour les restaurations, current entitlements et partages familiaux.
    public func redeemReferralCodeForPurchase(
        code: String,
        refereeId: String,
        programId: String,
        purchase: PurchaseAttribution,
        deviceId: String? = nil
    ) async throws -> RedeemResponse? {
        guard purchase.shouldCreateReferral else { return nil }
        return try await redeemReferralCode(code: code, refereeId: refereeId, programId: programId, deviceId: deviceId)
    }

    /// Valide un code de parrainage pour un programme précis via sa clé publique.
    /// - Parameters:
    ///   - code: Code saisi ou extrait d'un lien deep link
    ///   - refereeId: Identifiant opaque du nouvel utilisateur
    ///   - programKey: Clé publique du programme (prk_...)
    ///   - deviceId: Identifiant stable de l'appareil (automatique si nil)
    public func redeemReferralCode(
        code: String,
        refereeId: String,
        programKey: String,
        deviceId: String? = nil
    ) async throws -> RedeemResponse {
        let resolvedDeviceId = deviceId ?? KeychainDeviceID.value
        let bodyJSON = JSONBuilder.redeemCode(code: code, refereeId: refereeId, deviceId: resolvedDeviceId, programKey: programKey)
        let payload  = buildPayload(bodyJSON: bodyJSON)
        return try await apiClient.call(function: "redeemReferralCode", payload: payload)
    }

    /// Valide un code après un achat StoreKit éligible pour un programme précis via sa clé publique.
    /// Retourne nil sans appel réseau pour les restaurations, current entitlements et partages familiaux.
    public func redeemReferralCodeForPurchase(
        code: String,
        refereeId: String,
        programKey: String,
        purchase: PurchaseAttribution,
        deviceId: String? = nil
    ) async throws -> RedeemResponse? {
        guard purchase.shouldCreateReferral else { return nil }
        return try await redeemReferralCode(code: code, refereeId: refereeId, programKey: programKey, deviceId: deviceId)
    }

    /// Statut de parrainage d'un utilisateur pour un programme.
    /// Permet d'afficher « Vous avez été parrainé » ou « Vous avez parrainé N amis »
    /// et de proposer le tarif parrainage.
    /// - Parameters:
    ///   - userId: Identifiant opaque de l'utilisateur (le même que referrerId / refereeId)
    ///   - programKey: Clé publique du programme (prk_...)
    public func getReferralStatus(
        userId: String,
        programKey: String
    ) async throws -> ReferralStatusResponse {
        let bodyJSON = JSONBuilder.referralStatus(userId: userId, programKey: programKey)
        let payload  = buildPayload(bodyJSON: bodyJSON)
        return try await apiClient.call(function: "getReferralStatus", payload: payload)
    }

    /// Crée un parrainage directement (sans code).
    /// - Parameters:
    ///   - referrerId: Identifiant opaque du parrain
    ///   - refereeId: Identifiant opaque du filleul
    ///   - programId: ObjectId du programme
    ///   - metadata: Données optionnelles (plan, montant...)
    ///   - idempotencyKey: Clé d'idempotence pour éviter les doublons
    public func createReferral(
        referrerId: String,
        refereeId: String,
        programId: String,
        metadata: [String: Any]? = nil,
        idempotencyKey: String? = nil
    ) async throws -> ReferralResponse {
        let bodyJSON = JSONBuilder.createReferral(
            referrerId: referrerId,
            refereeId:  refereeId,
            programId:  programId,
            metadata:   metadata,
            idempotencyKey: idempotencyKey
        )
        let payload = buildPayload(bodyJSON: bodyJSON)
        return try await apiClient.call(function: "createReferral", payload: payload)
    }

    /// Crée un parrainage uniquement pour un achat StoreKit direct.
    /// Retourne nil sans appel réseau pour les restaurations, current entitlements et partages familiaux.
    public func createReferralForPurchase(
        referrerId: String,
        refereeId: String,
        programId: String,
        purchase: PurchaseAttribution,
        metadata: [String: Any]? = nil,
        idempotencyKey: String? = nil
    ) async throws -> ReferralResponse? {
        guard purchase.shouldCreateReferral else { return nil }
        return try await createReferral(
            referrerId: referrerId,
            refereeId: refereeId,
            programId: programId,
            metadata: mergeMetadata(metadata, purchase: purchase),
            idempotencyKey: idempotencyKey
        )
    }
}
