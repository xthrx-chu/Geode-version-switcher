import Foundation
import CryptoKit

public enum GVSVersionManagerError: Error, LocalizedError {
    case duplicateArchive, installationNotFound, activeInstallationCannotBeRemoved, integrityMismatch

    public var errorDescription: String? {
        switch self {
        case .duplicateArchive: return "This IPA is already registered."
        case .installationNotFound: return "The selected installation no longer exists."
        case .activeInstallationCannotBeRemoved: return "Select another installation before removing the active version."
        case .integrityMismatch: return "The stored IPA no longer matches its recorded SHA-256."
        }
    }
}

public actor GVSVersionManager {
    public let rootURL: URL
    private let inspector: GVSIPAInspector
    private let fileManager: FileManager
    private var registry: GVSRegistry

    private var registryURL: URL { rootURL.appendingPathComponent("registry.json") }
    private var installationsURL: URL { rootURL.appendingPathComponent("Installations", isDirectory: true) }

    public init(rootURL: URL? = nil, inspector: GVSIPAInspector = GVSIPAInspector(), fileManager: FileManager = .default) throws {
        self.fileManager = fileManager
        self.inspector = inspector
        if let rootURL {
            self.rootURL = rootURL
        } else {
            let base = try fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            self.rootURL = base.appendingPathComponent("GeodeVersionSwitcher", isDirectory: true)
        }
        self.registry = GVSRegistry()
        try fileManager.createDirectory(at: self.rootURL, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: self.rootURL.appendingPathComponent("Installations", isDirectory: true), withIntermediateDirectories: true)
        let registryURL = self.rootURL.appendingPathComponent("registry.json")
        if fileManager.fileExists(atPath: registryURL.path) {
            let data = try Data(contentsOf: registryURL)
            let loaded = try JSONDecoder.gvs.decode(GVSRegistry.self, from: data)
            guard loaded.schemaVersion == 1 else {
                throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Unsupported GVS registry schema."))
            }
            self.registry = loaded
        }
    }

    public func snapshot() -> GVSRegistry { registry }

    @discardableResult
    public func importIPA(at sourceURL: URL) throws -> GVSInstallation {
        let inspection = try inspector.inspect(sourceURL)
        guard !registry.installations.contains(where: { $0.ipaSHA256 == inspection.sha256 }) else {
            throw GVSVersionManagerError.duplicateArchive
        }
        let id = UUID()
        let directory = installationsURL.appendingPathComponent(id.uuidString, isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let destination = directory.appendingPathComponent("source.ipa")
        do {
            try fileManager.copyItem(at: sourceURL, to: destination)
            guard try Self.sha256(of: destination) == inspection.sha256 else {
                throw GVSVersionManagerError.integrityMismatch
            }
            let installation = GVSInstallation(
                id: id,
                displayName: "Geometry Dash \(inspection.gameVersion)",
                gameVersion: inspection.gameVersion,
                buildVersion: inspection.buildVersion,
                bundleIdentifier: inspection.bundleIdentifier,
                executableName: inspection.executableName,
                architectures: inspection.architectures,
                ipaSHA256: inspection.sha256,
                sourceFileName: inspection.originalFileName
            )
            registry.installations.append(installation)
            if registry.activeInstallationID == nil { registry.activeInstallationID = id }
            try persist()
            return installation
        } catch {
            try? fileManager.removeItem(at: directory)
            throw error
        }
    }

    /// Stages the selected IPA's .app bundle into the Geode host's Applications directory.
    /// This operation does not read or write game save data.
    public func stageApplication(for id: UUID, using store: GVSApplicationStore) throws -> URL {
        guard let installation = registry.installations.first(where: { $0.id == id }) else {
            throw GVSVersionManagerError.installationNotFound
        }
        return try store.stageApplication(
            from: sourceIPA(for: id),
            version: installation.gameVersion,
            installationID: installation.id
        )
    }

    public func select(_ id: UUID) throws {
        guard registry.installations.contains(where: { $0.id == id }) else {
            throw GVSVersionManagerError.installationNotFound
        }
        registry.activeInstallationID = id
        try persist()
    }

    public func remove(_ id: UUID) throws {
        guard registry.installations.contains(where: { $0.id == id }) else {
            throw GVSVersionManagerError.installationNotFound
        }
        guard registry.activeInstallationID != id else {
            throw GVSVersionManagerError.activeInstallationCannotBeRemoved
        }
        let directory = installationsURL.appendingPathComponent(id.uuidString, isDirectory: true)
        let quarantine = installationsURL.appendingPathComponent(".remove-\(UUID().uuidString)", isDirectory: true)
        if fileManager.fileExists(atPath: directory.path) {
            try fileManager.moveItem(at: directory, to: quarantine)
        }
        let previous = registry
        registry.installations.removeAll { $0.id == id }
        do {
            try persist()
            try? fileManager.removeItem(at: quarantine)
        } catch {
            registry = previous
            if fileManager.fileExists(atPath: quarantine.path) {
                try? fileManager.moveItem(at: quarantine, to: directory)
            }
            throw error
        }
    }

    public func sourceIPA(for id: UUID) throws -> URL {
        guard let item = registry.installations.first(where: { $0.id == id }) else {
            throw GVSVersionManagerError.installationNotFound
        }
        let url = installationsURL.appendingPathComponent(id.uuidString, isDirectory: true).appendingPathComponent("source.ipa")
        guard fileManager.fileExists(atPath: url.path), try Self.sha256(of: url) == item.ipaSHA256 else {
            throw GVSVersionManagerError.integrityMismatch
        }
        return url
    }

    private func persist() throws {
        try JSONEncoder.gvs.encode(registry).write(to: registryURL, options: .atomic)
    }

    private static func sha256(of url: URL) throws -> String {
        SHA256.hash(data: try Data(contentsOf: url, options: [.mappedIfSafe]))
            .map { String(format: "%02x", $0) }.joined()
    }
}

enum GVSDateCoding {
    static func encode(_ date: Date, to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(date.timeIntervalSince1970)
    }

    static func decode(from decoder: Decoder) throws -> Date {
        let container = try decoder.singleValueContainer()
        if let timestamp = try? container.decode(Double.self) {
            return Date(timeIntervalSince1970: timestamp)
        }
        if let value = try? container.decode(String.self) {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: value) { return date }
            formatter.formatOptions = [.withInternetDateTime]
            if let date = formatter.date(from: value) { return date }
        }
        throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid GVS registry date.")
    }
}

private extension JSONEncoder {
    static var gvs: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .custom(GVSDateCoding.encode)
        return encoder
    }
}

private extension JSONDecoder {
    static var gvs: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom(GVSDateCoding.decode)
        return decoder
    }
}
