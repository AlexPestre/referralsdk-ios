import Foundation

/// Compteurs du parrain pour l'écran de l'app (`referrerStats`). Aucun montant.
public struct ReferrerStats: Decodable, Sendable, Equatable {
    /// Filleuls (parrainages non annulés).
    public let refereeCount: Int
    /// Filleuls distincts ayant acheté.
    public let buyerCount: Int
    /// Achats attribués (remboursements exclus).
    public let purchaseCount: Int

    public init(refereeCount: Int, buyerCount: Int, purchaseCount: Int) {
        self.refereeCount = refereeCount
        self.buyerCount = buyerCount
        self.purchaseCount = purchaseCount
    }
}
