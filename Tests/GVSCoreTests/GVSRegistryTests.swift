import XCTest
@testable import GVSCore

final class GVSRegistryTests: XCTestCase {
    func testRegistryRoundTrip() throws {
        let installation = GVSInstallation(
            displayName: "Geometry Dash 2.209",
            gameVersion: "2.209",
            buildVersion: "20900",
            bundleIdentifier: "com.robtop.geometryjump",
            executableName: "GeometryDash",
            architectures: ["arm64"],
            ipaSHA256: String(repeating: "a", count: 64),
            sourceFileName: "gd.ipa"
        )
        let registry = GVSRegistry(installations: [installation], activeInstallationID: installation.id)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .custom(GVSDateCoding.encode)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom(GVSDateCoding.decode)
        let decoded = try decoder.decode(GVSRegistry.self, from: encoder.encode(registry))

        XCTAssertEqual(decoded.schemaVersion, registry.schemaVersion)
        XCTAssertEqual(decoded.activeInstallationID, registry.activeInstallationID)
        XCTAssertEqual(decoded.installations.count, 1)
        let restored = try XCTUnwrap(decoded.installations.first)
        XCTAssertEqual(restored.id, installation.id)
        XCTAssertEqual(restored.displayName, installation.displayName)
        XCTAssertEqual(restored.gameVersion, installation.gameVersion)
        XCTAssertEqual(restored.buildVersion, installation.buildVersion)
        XCTAssertEqual(restored.bundleIdentifier, installation.bundleIdentifier)
        XCTAssertEqual(restored.executableName, installation.executableName)
        XCTAssertEqual(restored.architectures, installation.architectures)
        XCTAssertEqual(restored.ipaSHA256, installation.ipaSHA256)
        XCTAssertEqual(restored.sourceFileName, installation.sourceFileName)
        XCTAssertEqual(restored.state, installation.state)
        XCTAssertEqual(
            restored.importedAt.timeIntervalSince1970,
            installation.importedAt.timeIntervalSince1970,
            accuracy: 0.001
        )
    }
}
