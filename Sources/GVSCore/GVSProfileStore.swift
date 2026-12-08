import Foundation

public struct GVSProfileStore: Sendable {
    public let rootURL: URL
    private let fileManager: FileManager

    public init(rootURL: URL, fileManager: FileManager = .default) {
        self.rootURL = rootURL
        self.fileManager = fileManager
    }

    public func profileDirectory(for installationID: UUID) throws -> URL {
        let url = rootURL.appendingPathComponent("Profiles", isDirectory: true)
            .appendingPathComponent(installationID.uuidString, isDirectory: true)
        try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    public func modsDirectory(for installationID: UUID) throws -> URL {
        let url = try profileDirectory(for: installationID).appendingPathComponent("mods", isDirectory: true)
        try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    public func settingsDirectory(for installationID: UUID) throws -> URL {
        let url = try profileDirectory(for: installationID).appendingPathComponent("settings", isDirectory: true)
        try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
