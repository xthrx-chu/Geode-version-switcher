import Foundation

/// Native launcher adapter used by the standalone Geode launcher tweak.
public struct GVSNativeTweakLaunchAdapter: GVSLaunchAdapter {
    public let identifier = "native-tweak"
    private let bridge: any GVSNativeRuntimeBridge
    private let applicationStore: GVSApplicationStore

    public init(bridge: any GVSNativeRuntimeBridge, applicationStore: GVSApplicationStore) {
        self.bridge = bridge
        self.applicationStore = applicationStore
    }

    public func prepareAndLaunch(_ installation: GVSInstallation, sourceIPA: URL) async throws {
        guard installation.bundleIdentifier == "com.robtop.geometryjump" else {
            throw GVSAdapterError.unsupportedBundleIdentifier(installation.bundleIdentifier)
        }
        guard await bridge.isRuntimeAvailable() else {
            throw GVSAdapterError.nativeRuntimeUnavailable
        }
        _ = try applicationStore.stageApplication(
            from: sourceIPA,
            version: installation.gameVersion,
            installationID: installation.id
        )
        try await bridge.selectPreinstalledGame(
            bundleIdentifier: installation.bundleIdentifier,
            version: installation.gameVersion,
            installationID: installation.id
        )
        try await bridge.launchSelectedGame()
    }
}
