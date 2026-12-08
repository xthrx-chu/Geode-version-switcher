import Foundation

/// Adapter for a native Geode/iOS tweak running inside an already-installed,
/// supported host. iOS app bundles are signed and sandboxed: this adapter
/// intentionally does not patch, replace, re-sign, or install an IPA.
public struct GVSNativeTweakLaunchAdapter: GVSLaunchAdapter {
    public let identifier = "native-tweak"
    private let bridge: any GVSNativeRuntimeBridge

    public init(bridge: any GVSNativeRuntimeBridge) {
        self.bridge = bridge
    }

    public func prepareAndLaunch(_ installation: GVSInstallation, sourceIPA: URL) async throws {
        guard installation.bundleIdentifier == "com.robtop.geometryjump" else {
            throw GVSAdapterError.unsupportedBundleIdentifier(installation.bundleIdentifier)
        }
        guard await bridge.isRuntimeAvailable() else {
            throw GVSAdapterError.nativeRuntimeUnavailable
        }
        try await bridge.selectPreinstalledGame(
            bundleIdentifier: installation.bundleIdentifier,
            version: installation.gameVersion
        )
        try await bridge.launchSelectedGame()
    }
}
