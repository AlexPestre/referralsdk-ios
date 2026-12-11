# Changelog — ReferralSDK iOS

## 1.4.0 (préparée, non publiée)

Ajouts, aucune rupture ; iOS 16 / macOS 13 inchangés.

- Mode « SDK seul » : clé de parrain remise au premier code (`generateReferralCode` envoie `deviceIdHash`),
  rangée dans le Keychain (`AfterFirstUnlockThisDeviceOnly`, sans iCloud).
- `referrerSpaceURL(referrerId:displayName:locale:)` et `openReferrerSpace(referrerId:displayName:)` :
  lien à usage unique vers l'espace parrain, signé par la clé (HMAC, horodatage, nonce).
- `referrerStats(referrerId:)` → `ReferrerStats` (filleuls, acheteurs, achats ; aucun montant), signé par la clé de parrain.
- `hasReferrerKey(referrerId:)`, `claimReferrerKey(referrerId:code:)` (rattrapage des parrains créés avant 1.4.0),
  `rotateReferrerKey(referrerId:)`.
- Nouvelle erreur `ReferrerSpaceError` (l'énumération `ReferralSDKError` n'est pas modifiée).
- `ReferralSDK.sdkVersion = "1.4.0"`.

## 1.3.0

- `getReferralStatus`, achats StoreKit (`redeemReferralCodeForPurchase`, `createReferralForPurchase`).
