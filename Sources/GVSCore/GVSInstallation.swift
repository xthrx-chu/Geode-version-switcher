import Foundation

public enum GVSInstallationState: String, Codable, Sendable {
    case imported
    case prepared
    case installed
    case unavailable
}

public struct GVSInstallation: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var displayName: String
    public let gameVersion: String
    public let buildVersion: String?
    public let bundleIdentifier: String
    public let executableName: String
    public let architectures: [String]
    public let ipaSHA256: String
    public let sourceFileName: String
    public let importedAt: Date
    public var state: GVSInstallationState

    public init(
        id: UUID = UUID(),
        displayName: String,
        gameVersion: String,
        buildVersion: String?,
        bundleIdentifier: String,
        executableName: String,
        architectures: [String],
        ipaSHA256: String,
        sourceFileName: String,
        importedAt: Date = Date(),
        state: GVSInstallationState = .imported
    ) {
        self.id = id
        self.displayName = displayName
        self.gameVersion = gameVersion
        self.buildVersion = buildVersion
        self.bundleIdentifier = bundleIdentifier
        self.executableName = executableName
        self.architectures = architectures
        self.ipaSHA256 = ipaSHA256
        self.sourceFileName = sourceFileName
        self.importedAt = importedAt
        self.state = state
    }
}

public struct GVSRegistry: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var installations: [GVSInstallation]
    public var activeInstallationID: UUID?

    public init(
        schemaVersion: Int = 1,
        installations: [GVSInstallation] = [],
        activeInstallationID: UUID? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.installations = installations
        self.activeInstallationID = activeInstallationID
    }
}
