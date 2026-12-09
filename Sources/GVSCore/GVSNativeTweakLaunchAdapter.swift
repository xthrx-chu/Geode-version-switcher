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
        let stagedURL = applicationStore.applicationURL(version: installation.gameVersion, installationID: installation.id)
        if !FileManager.default.fileExists(atPath: stagedURL.path) {
            _ = try applicationStore.stageApplication(
                from: sourceIPA,
                version: installation.gameVersion,
                installationID: installation.id
            )
        }
        try Self.validateStagedApplication(at: stagedURL, installation: installation)
        try await bridge.selectPreinstalledGame(
            bundleIdentifier: installation.bundleIdentifier,
            version: installation.gameVersion,
            installationID: installation.id
        )
        try await bridge.launchSelectedGame()
    }

    private static func validateStagedApplication(at url: URL, installation: GVSInstallation) throws {
        guard let data = try? Data(contentsOf: url.appendingPathComponent("Info.plist")),
              let info = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              info["CFBundleIdentifier"] as? String == installation.bundleIdentifier,
              info["CFBundleShortVersionString"] as? String == installation.gameVersion,
              info["CFBundleExecutable"] as? String == installation.executableName,
              let executable = info["CFBundleExecutable"] as? String,
              !executable.contains("/"),
              !executable.contains("\\"),
              FileManager.default.fileExists(atPath: url.appendingPathComponent(executable).path) else {
            throw GVSApplicationStoreError.invalidExistingApplication
        }
    }
}
