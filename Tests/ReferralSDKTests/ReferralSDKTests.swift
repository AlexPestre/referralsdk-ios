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
        XCTAssertNil(status.monthly)
    }

    func testReferralStatusMonthlyDecoding() throws {
        let data = Data("""
        {"userId":"user_A","programKey":"prk_123","programStatus":"active","isReferee":false,
         "referredAt":null,"refereeCount":3,"earnings":{"pending":0.6,"settled":5,"currency":"EUR"},
         "byProduct":[{"productId":"pack60","sales":1,"earned":0.4},{"productId":"pack20","sales":1,"earned":0.2}],
         "monthly":[{"month":"2026-12","referees":2,"buyers":1,"sales":2,"earned":0.6,"settled":5,
                     "products":[{"productId":"pack60","sales":1,"earned":0.4},{"productId":"pack20","sales":1,"earned":0.2}]},
                    {"month":"2026-11","referees":1,"buyers":1,"sales":1,"earned":5,"settled":0}]}
        """.utf8)
        let status = try JSONDecoder().decode(ReferralStatusResponse.self, from: data)
        XCTAssertEqual(status.monthly?.count, 2)
        XCTAssertEqual(status.monthly?.first?.month, "2026-12")
        XCTAssertEqual(status.monthly?.first?.buyers, 1)
        XCTAssertEqual(status.monthly?.first?.settled ?? 0, 5, accuracy: 0.001)
        XCTAssertEqual(status.monthly?.first?.products?.first?.productId, "pack60")
        XCTAssertNil(status.monthly?.last?.products)
        XCTAssertEqual(status.byProduct?.count, 2)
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
}
