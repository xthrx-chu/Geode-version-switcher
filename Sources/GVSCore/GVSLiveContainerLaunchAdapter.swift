import Foundation

/// Concrete GVS adapter for a LiveContainer-hosted launcher integration.
/// The bridge must be implemented by the pinned LiveContainer app target.
public actor GVSLiveContainerLaunchAdapter: GVSLaunchAdapter {
    public nonisolated let identifier = "livecontainer"
    private let bridge: any GVSLiveContainerBridge
    private let mappingURL: URL
    private var mappings: [UUID: String]

    public init(bridge: any GVSLiveContainerBridge, mappingURL: URL) throws {
        self.bridge = bridge
        self.mappingURL = mappingURL
        if FileManager.default.fileExists(atPath: mappingURL.path) {
            do {
                mappings = try JSONDecoder().decode([UUID: String].self, from: Data(contentsOf: mappingURL))
            } catch {
                throw GVSAdapterError.invalidMapping
            }
        } else {
            mappings = [:]
        }
    }

    public func prepareAndLaunch(_ installation: GVSInstallation, sourceIPA: URL) async throws {
        guard installation.bundleIdentifier == "com.robtop.geometryjump" else {
            throw GVSAdapterError.unsupportedBundleIdentifier(installation.bundleIdentifier)
        }
        let identifier: String
        if let existing = mappings[installation.id] {
            identifier = existing
        } else {
            identifier = try await bridge.importGuestApplication(
                from: sourceIPA,
                stableIdentifier: "gvs-\(installation.id.uuidString.lowercased())"
            )
            mappings[installation.id] = identifier
            try persistMappings()
        }
        try await bridge.launchGuestApplication(identifier: identifier)
    }

    public func mappedGuestIdentifier(for installationID: UUID) -> String? {
        mappings[installationID]
    }

    /// Removes only the GVS mapping. It deliberately does not uninstall the
    /// guest app; deletion must be a separate, explicit user action.
    public func forgetMapping(for installationID: UUID) throws {
        mappings.removeValue(forKey: installationID)
        try persistMappings()
    }

    private func persistMappings() throws {
        try FileManager.default.createDirectory(
            at: mappingURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder.gvsAdapter.encode(mappings)
        try data.write(to: mappingURL, options: .atomic)
    }
}

private extension JSONEncoder {
    static var gvsAdapter: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}
