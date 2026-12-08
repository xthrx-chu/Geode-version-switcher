import XCTest
@testable import GVSCore

final class GVSCompatibilityEngineTests: XCTestCase {
    func testExactVerifiedRule() {
        let engine = GVSCompatibilityEngine(rules: [
            .init(gameVersion: "2.209", geodeVersion: "test-loader", status: .verified, evidence: "device test")
        ])
        XCTAssertEqual(engine.evaluate(gameVersion: "2.209", geodeVersion: "test-loader").status, .verified)
    }

    func testMissingRuleFailsClosed() {
        let engine = GVSCompatibilityEngine(rules: [])
        let result = engine.evaluate(gameVersion: "2.208", geodeVersion: "latest")
        XCTAssertEqual(result.status, .unknown)
        XCTAssertFalse(result.mayProceed)
    }

    func testReportedIsNotVerifiedButMayProceedWithWarning() {
        let engine = GVSCompatibilityEngine(rules: [
            .init(gameVersion: "2.208", geodeVersion: "loader", status: .reported, evidence: "upstream metadata")
        ])
        let result = engine.evaluate(gameVersion: "2.208", geodeVersion: "loader")
        XCTAssertEqual(result.status, .reported)
        XCTAssertTrue(result.mayProceed)
    }
}
