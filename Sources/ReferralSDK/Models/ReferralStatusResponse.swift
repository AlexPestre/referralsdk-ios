import Foundation

/// Statut de parrainage d'un utilisateur pour un programme (`getReferralStatus`).
public struct ReferralStatusResponse: Decodable, Sendable {
    /// Identifiant demandé.
    public let userId: String
    /// Clé publique du programme (prk_...).
    public let programKey: String?
    /// Statut du programme : "active" ou "paused".
    public let programStatus: String?
    /// `true` si cet utilisateur a validé un code (il est filleul).
    public let isReferee: Bool
    /// Date ISO 8601 du parrainage de cet utilisateur, s'il est filleul.
    public let referredAt: String?
    /// Nombre de filleuls de cet utilisateur (parrainages non annulés).
    public let refereeCount: Int
    /// Gains du parrain.
    public let earnings: Earnings

    public struct Earnings: Decodable, Sendable {
        /// Montant gagné en attente de paiement.
        public let pending: Double
        /// Montant déjà payé.
        public let settled: Double
        /// Devise ISO 4217 (ex. "EUR").
        public let currency: String

        public init(pending: Double, settled: Double, currency: String) {
            self.pending  = pending
            self.settled  = settled
            self.currency = currency
        }
    }

    /// `true` si l'utilisateur a parrainé au moins un ami.
    public var hasReferredFriends: Bool { refereeCount > 0 }

    /// `true` si l'utilisateur a droit au tarif parrainage (filleul ou parrain).
    public var isEligibleForReferralPricing: Bool { isReferee || refereeCount > 0 }

    public init(
        userId: String,
        programKey: String?,
        programStatus: String?,
        isReferee: Bool,
        referredAt: String?,
        refereeCount: Int,
        earnings: Earnings
    ) {
        self.userId        = userId
        self.programKey    = programKey
        self.programStatus = programStatus
        self.isReferee     = isReferee
        self.referredAt    = referredAt
        self.refereeCount  = refereeCount
        self.earnings      = earnings
    }
}
