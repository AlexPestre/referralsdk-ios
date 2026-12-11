import XCTest
@testable import ReferralSDK

final class ReferralSDKTests: XCTestCase {

    func testJSONBuilderGenerateCode() {
        let json = JSONBuilder.generateCode(referrerId: "user_A", programId: "prog_1", customCode: nil)
        XCTAssertEqual(json, "{\"referrerId\":\"user_A\",\"programId\":\"prog_1\"}")
    }

    func testJSONBuilderGenerateCodeWithCustom() {
        let json = JSONBuilder.generateCode(referrerId: "user_A", programId: "prog_1", customCode: "ALEX25")
        XCTAssertEqual(json, "{\"referrerId\":\"user_A\",\"programId\":\"prog_1\",\"customCode\":\"ALEX25\"}")
    }

    func testJSONBuilderGenerateCodeWithProgramKey() {
        let json = JSONBuilder.generateCode(referrerId: "user_A", programKey: "prk_123", customCode: nil)
        XCTAssertEqual(json, "{\"referrerId\":\"user_A\",\"programKey\":\"prk_123\"}")
    }

    func testJSONBuilderRedeemCode() {
        let json = JSONBuilder.redeemCode(code: "ABC123", refereeId: "user_B", deviceId: nil)
        XCTAssertEqual(json, "{\"code\":\"ABC123\",\"refereeId\":\"user_B\"}")
    }

    func testJSONBuilderRedeemCodeWithProgramKey() {
        let json = JSONBuilder.redeemCode(code: "ABC123", refereeId: "user_B", deviceId: "device_1", programKey: "prk_123")
        XCTAssertEqual(json, "{\"code\":\"ABC123\",\"refereeId\":\"user_B\",\"deviceId\":\"device_1\",\"programKey\":\"prk_123\"}")
    }

    func testJSONBuilderReferralStatus() {
        let json = JSONBuilder.referralStatus(userId: "user_A", programKey: "prk_123")
        XCTAssertEqual(json, "{\"userId\":\"user_A\",\"programKey\":\"prk_123\"}")
    }

    func testReferralStatusResponseDecoding() throws {
        let data = Data("""
        {"userId":"user_A","programKey":"prk_123","programStatus":"active","isReferee":false,
         "referredAt":null,"refereeCount":2,"earnings":{"pending":5.2,"settled":2,"currency":"EUR"}}
        """.utf8)
        let status = try JSONDecoder().decode(ReferralStatusResponse.self, from: data)
        XCTAssertFalse(status.isReferee)
        XCTAssertEqual(status.refereeCount, 2)
        XCTAssertTrue(status.hasReferredFriends)
        XCTAssertTrue(status.isEligibleForReferralPricing)
        XCTAssertEqual(status.earnings.pending, 5.2, accuracy: 0.001)
        XCTAssertEqual(status.earnings.settled, 2, accuracy: 0.001)
        XCTAssertEqual(status.earnings.currency, "EUR")
    }

    func testJSONBuilderEscaping() {
        let json = JSONBuilder.generateCode(referrerId: "user\"A", programId: "prog\\1", customCode: nil)
        XCTAssertEqual(json, "{\"referrerId\":\"user\\\"A\",\"programId\":\"prog\\\\1\"}")
    }

    func testHMACHelperProducesConsistentSignature() {
        // Le même body + secret doit produire le même hash (pas le même timestamp, mais même structure)
        let (sig1, ts1) = HMACHelper.sign(bodyJSON: "{\"test\":\"value\"}", hmacSecret: "secret")
        XCTAssertFalse(sig1.isEmpty)
        XCTAssertFalse(ts1.isEmpty)
        XCTAssertEqual(sig1.count, 64) // SHA256 = 32 bytes = 64 hex chars
    }

    func testKeychainDeviceIDIsStable() {
        let id1 = KeychainDeviceID.value
        let id2 = KeychainDeviceID.value
        XCTAssertEqual(id1, id2)
        XCTAssertFalse(id1.isEmpty)
    }

    func testPurchaseAttributionAllowsOnlyDirectPurchases() {
        XCTAssertTrue(PurchaseAttribution(source: .purchase).shouldCreateReferral)
        XCTAssertFalse(PurchaseAttribution(source: .restore).shouldCreateReferral)
        XCTAssertFalse(PurchaseAttribution(source: .currentEntitlement).shouldCreateReferral)
        XCTAssertFalse(PurchaseAttribution(source: .familyShared).shouldCreateReferral)
        XCTAssertFalse(PurchaseAttribution(source: .purchase, ownershipType: "familyShared").shouldCreateReferral)
    }

    // Même vecteur que backend/cloud (referrerKeys.computeProof) : SDK et serveur doivent concorder.
    func testReferrerKeyProofMatchesServer() {
        let msg = RequestSigner.message(action: "login", apiKeyPublic: "rk_pub_test1234", keyId: "abcdefghijklmnop",
                                        referrerId: "u1", ts: 1700000000, nonce: "nonce-nonce-nonce", extra: "ab")
        XCTAssertEqual(RequestSigner.proof(secret: String(repeating: "S", count: 43), message: msg),
                       "b4303366d02ebf71cd6f0444819664718d73af5caef593016f38c16d5075b7e5")
    }

    func testRandomTokenIsBase64URL43() {
        let t = RequestSigner.randomBase64URL(bytes: 32)
        XCTAssertEqual(t.count, 43)
        XCTAssertNil(t.range(of: "[^A-Za-z0-9_-]", options: .regularExpression))
    }

    func testReferralCodeResponseDecodesReferrerKey() throws {
        let data = Data(#"{"objectId":"o","code":"ABC","referrerId":"u1","status":"active","createdAt":null,"referrerKey":{"keyId":"abcdefghijklmnop","secret":"x"}}"#.utf8)
        let r = try JSONDecoder().decode(ReferralCodeResponse.self, from: data)
        XCTAssertEqual(r.referrerKey?.keyId, "abcdefghijklmnop")
        let old = Data(#"{"objectId":"o","code":"ABC","referrerId":"u1","status":"active"}"#.utf8)
        XCTAssertNil(try JSONDecoder().decode(ReferralCodeResponse.self, from: old).referrerKey)
    }

    func testSDKVersion() {
        XCTAssertEqual(ReferralSDK.sdkVersion, "1.4.0")
    }
}
