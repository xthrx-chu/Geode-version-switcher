import XCTest
@testable import GVSCore

final class GVSAdapterContractTests: XCTestCase {
    func testNativeAdapterRejectsWrongBundleIdentifierBeforeCallingBridge() async throws {
        let bridge = NativeBridgeStub(available: true)
        let adapter = GVSNativeTweakLaunchAdapter(
            bridge: bridge,
            applicationStore: GVSApplicationStore(geodeDirectoryURL: URL(fileURLWithPath: "/tmp/gvs-test"))
        )
        let installation = GVSInstallation(
            displayName: "Other app",
            gameVersion: "2.2",
            buildVersion: nil,
            bundleIdentifier: "example.invalid",
            executableName: "Game",
            architectures: ["arm64"],
            ipaSHA256: String(repeating: "a", count: 64),
            sourceFileName: "game.ipa"
        )

        do {
            try await adapter.prepareAndLaunch(installation, sourceIPA: URL(fileURLWithPath: "/tmp/game.ipa"))
            XCTFail("Expected unsupported bundle identifier")
        } catch let error as GVSAdapterError {
            guard case .unsupportedBundleIdentifier = error else {
                return XCTFail("Unexpected adapter error: \(error)")
            }
        }
        let launchCount = await bridge.launchCount
        XCTAssertEqual(launchCount, 0)
    }

    func testNativeAdapterFailsClosedWhenRuntimeIsUnavailable() async throws {
        let bridge = NativeBridgeStub(available: false)
        let adapter = GVSNativeTweakLaunchAdapter(
            bridge: bridge,
            applicationStore: GVSApplicationStore(geodeDirectoryURL: URL(fileURLWithPath: "/tmp/gvs-test"))
        )
        let installation = GVSInstallation(
            displayName: "Geometry Dash",
            gameVersion: "2.2",
            buildVersion: nil,
            bundleIdentifier: "com.robtop.geometryjump",
            executableName: "GeometryDash",
            architectures: ["arm64"],
            ipaSHA256: String(repeating: "b", count: 64),
            sourceFileName: "game.ipa"
        )

        do {
            try await adapter.prepareAndLaunch(installation, sourceIPA: URL(fileURLWithPath: "/tmp/game.ipa"))
            XCTFail("Expected unavailable runtime")
        } catch let error as GVSAdapterError {
            XCTAssertEqual(error.localizedDescription, GVSAdapterError.nativeRuntimeUnavailable.localizedDescription)
        }
        let launchCount = await bridge.launchCount
        XCTAssertEqual(launchCount, 0)
    }
}

private actor NativeBridgeStub: GVSNativeRuntimeBridge {
    let available: Bool
    private(set) var launchCount = 0

    init(available: Bool) { self.available = available }

    func isRuntimeAvailable() async -> Bool { available }
    func selectPreinstalledGame(bundleIdentifier: String, version: String, installationID: UUID) async throws {}
    func launchSelectedGame() async throws { launchCount += 1 }
}
