import Foundation

public struct GVSBackupRecord: Codable, Identifiable, Sendable {
    public let id: UUID
    public let installationID: UUID
    public let createdAt: Date
    public let directoryName: String
}

public struct GVSSaveBackupStore: Sendable {
    public let rootURL: URL
    private let fileManager: FileManager

    public init(rootURL: URL, fileManager: FileManager = .default) {
        self.rootURL = rootURL
        self.fileManager = fileManager
    }

    public func createBackup(for installationID: UUID, from saveDirectory: URL) throws -> GVSBackupRecord {
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: saveDirectory.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw CocoaError(.fileNoSuchFile)
        }
        let id = UUID()
        let directoryName = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-") + "-" + id.uuidString
        let destination = rootURL.appendingPathComponent(installationID.uuidString, isDirectory: true)
            .appendingPathComponent(directoryName, isDirectory: true)
        try fileManager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        try fileManager.copyItem(at: saveDirectory, to: destination.appendingPathComponent("save-data", isDirectory: true))
        return GVSBackupRecord(id: id, installationID: installationID, createdAt: Date(), directoryName: directoryName)
    }

    public func restore(_ backup: GVSBackupRecord, to destination: URL) throws {
        guard !backup.directoryName.contains("/"), !backup.directoryName.contains("\\"),
              !backup.directoryName.contains("..") else {
            throw CocoaError(.fileReadInvalidFileName)
        }
        let backupRoot = rootURL.appendingPathComponent(backup.installationID.uuidString, isDirectory: true)
            .appendingPathComponent(backup.directoryName, isDirectory: true)
            .appendingPathComponent("save-data", isDirectory: true)
        guard fileManager.fileExists(atPath: backupRoot.path) else { throw CocoaError(.fileNoSuchFile) }
        try fileManager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        let staging = destination.deletingLastPathComponent().appendingPathComponent(".gvs-restore-\(UUID().uuidString)", isDirectory: true)
        try fileManager.copyItem(at: backupRoot, to: staging)
        let old = destination.deletingLastPathComponent().appendingPathComponent(".gvs-old-\(UUID().uuidString)", isDirectory: true)
        do {
            if fileManager.fileExists(atPath: destination.path) { try fileManager.moveItem(at: destination, to: old) }
            try fileManager.moveItem(at: staging, to: destination)
            try? fileManager.removeItem(at: old)
        } catch {
            try? fileManager.removeItem(at: destination)
            if fileManager.fileExists(atPath: old.path) { try? fileManager.moveItem(at: old, to: destination) }
            try? fileManager.removeItem(at: staging)
            throw error
        }
    }
}
