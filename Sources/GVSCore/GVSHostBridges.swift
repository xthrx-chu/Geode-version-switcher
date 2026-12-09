import Foundation

/// Implemented by the containing LiveContainer build. Keep LiveContainer's
/// internal models and APIs behind this boundary; do not expose them to GVSCore.
public protocol GVSLiveContainerBridge: Sendable {
    func importGuestApplication(from ipaURL: URL, stableIdentifier: String) async throws -> String
    func launchGuestApplication(identifier: String) async throws
    func removeGuestApplication(identifier: String) async throws
}

/// Implemented by an injected Geode/tweak runtime inside a supported host app.
/// This bridge selects a staged app and delegates preparation/signing to the host runtime.
public protocol GVSNativeRuntimeBridge: Sendable {
    func isRuntimeAvailable() async -> Bool
    func selectPreinstalledGame(bundleIdentifier: String, version: String, installationID: UUID) async throws
    func launchSelectedGame() async throws
}

public enum GVSAdapterError: Error, LocalizedError {
    case invalidMapping
    case mappingNotFound
    case hostRuntimeUnavailable
    case nativeRuntimeUnavailable
    case unsupportedBundleIdentifier(String)
    case hostRuntimeError(String)

    public var errorDescription: String? {
        switch self {
        case .invalidMapping: return "The adapter mapping file is invalid."
        case .mappingNotFound: return "No host application is mapped to this Geometry Dash version."
        case .hostRuntimeUnavailable: return "The LiveContainer bridge is unavailable in this build."
        case .nativeRuntimeUnavailable: return "The native tweak runtime is not installed in this process."
        case .unsupportedBundleIdentifier(let value): return "Unsupported game bundle identifier: \(value)"
        case .hostRuntimeError(let message): return message
        }
    }
}
