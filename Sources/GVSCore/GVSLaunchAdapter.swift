import Foundation

public enum GVSLaunchError: Error, LocalizedError {
    case noAdapterConfigured
    case installationNotPrepared
    case unsupportedEnvironment(String)
    case incompatibleLoader(GVSCompatibilityStatus)

    public var errorDescription: String? {
        switch self {
        case .noAdapterConfigured: return "No LiveContainer or native launch adapter has been configured."
        case .installationNotPrepared: return "The selected game version has not been installed by a supported adapter."
        case .unsupportedEnvironment(let reason): return "This launch environment is unsupported: \(reason)"
        case .incompatibleLoader(let status): return "The selected Geode loader compatibility is \(status.rawValue)."
        }
    }
}

public protocol GVSLaunchAdapter: Sendable {
    var identifier: String { get }
    func prepareAndLaunch(_ installation: GVSInstallation, sourceIPA: URL) async throws
}

public struct GVSLaunchCoordinator: Sendable {
    private let adapter: any GVSLaunchAdapter

    public init(adapter: any GVSLaunchAdapter) {
        self.adapter = adapter
    }

    public func launch(
        installation: GVSInstallation,
        sourceIPA: URL,
        compatibility: GVSCompatibilityResult
    ) async throws {
        guard compatibility.mayProceed else {
            throw GVSLaunchError.incompatibleLoader(compatibility.status)
        }
        try await adapter.prepareAndLaunch(installation, sourceIPA: sourceIPA)
    }
}

/// Safe default: importing and selecting versions works without pretending
/// that an undocumented LiveContainer/native launch route is available.
public struct GVSUnconfiguredLaunchAdapter: GVSLaunchAdapter {
    public let identifier = "unconfigured"

    public init() {}

    public func prepareAndLaunch(_ installation: GVSInstallation, sourceIPA: URL) async throws {
        throw GVSLaunchError.noAdapterConfigured
    }
}
