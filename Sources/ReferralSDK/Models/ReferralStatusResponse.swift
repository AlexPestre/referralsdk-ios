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
    /// Suivi mois par mois du parrain, du mois le plus récent au plus ancien
    /// (absent avec un serveur plus ancien).
    public let monthly: [MonthlyStat]?
    /// Ventes des filleuls par produit, depuis le début (absent avec un serveur plus ancien).
    public let byProduct: [ProductSales]?

    /// Ventes et commissions d'un produit.
    public struct ProductSales: Decodable, Sendable, Identifiable, Hashable {
        /// Identifiant du produit dans le store.
        public let productId: String
        /// Nombre de ventes (achats et renouvellements).
        public let sales: Int
        /// Commissions gagnées sur ces ventes.
        public let earned: Double

        public var id: String { productId }

        public init(productId: String, sales: Int, earned: Double) {
            self.productId = productId; self.sales = sales; self.earned = earned
        }
    }

    /// Activité du parrain sur un mois calendaire (UTC).
    public struct MonthlyStat: Decodable, Sendable, Identifiable, Hashable {
        /// Mois au format "AAAA-MM".
        public let month: String
        /// Nouveaux filleuls ce mois-ci.
        public let referees: Int
        /// Filleuls distincts ayant acheté ce mois-ci.
        public let buyers: Int
        /// Nombre de ventes (achats et renouvellements) ce mois-ci.
        public let sales: Int
        /// Commissions gagnées sur les ventes du mois.
        public let earned: Double
        /// Montant réglé au parrain ce mois-ci.
        public let settled: Double
        /// Ventes du mois par produit (absent avec un serveur plus ancien).
        public let products: [ProductSales]?

        public var id: String { month }

        public init(month: String, referees: Int, buyers: Int, sales: Int, earned: Double, settled: Double,
                    products: [ProductSales]? = nil) {
            self.month = month; self.referees = referees; self.buyers = buyers
            self.sales = sales; self.earned = earned; self.settled = settled
            self.products = products
        }
    }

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
        earnings: Earnings,
        monthly: [MonthlyStat]? = nil,
        byProduct: [ProductSales]? = nil
    ) {
        self.userId        = userId
        self.programKey    = programKey
        self.programStatus = programStatus
        self.isReferee     = isReferee
        self.referredAt    = referredAt
        self.refereeCount  = refereeCount
        self.earnings      = earnings
        self.monthly       = monthly
        self.byProduct     = byProduct
    }
}
