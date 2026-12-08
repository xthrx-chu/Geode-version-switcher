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
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(GVSRegistry.self, from: encoder.encode(registry))
        XCTAssertEqual(decoded, registry)
    }
}
