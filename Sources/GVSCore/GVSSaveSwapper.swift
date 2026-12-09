import Foundation

public struct GVSSaveProfile: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public let createdAt: Date

    public init(id: UUID = UUID(), name: String, createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
    }
}

public struct GVSSaveBackup: Identifiable, Equatable, Sendable {
    public let id: String
    public let createdAt: Date
    public init(id: String, createdAt: Date) { self.id = id; self.createdAt = createdAt }
}

public struct GVSSaveSwapperSettings: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var isEnabled: Bool
    public var profiles: [GVSSaveProfile]
    public var activeProfileID: UUID?

    public init(schemaVersion: Int = 1, isEnabled: Bool = false, profiles: [GVSSaveProfile] = [], activeProfileID: UUID? = nil) {
        self.schemaVersion = schemaVersion
        self.isEnabled = isEnabled
        self.profiles = profiles
        self.activeProfileID = activeProfileID
    }
}

public enum GVSSaveSwapperError: Error, LocalizedError {
    case disabled
    case invalidProfileName
    case profileNotFound
    case duplicateProfileName
    case saveDirectoryUnavailable
    case unsafeStorageLayout
    case transactionFailed(String)

    public var errorDescription: String? {
        switch self {
        case .disabled: return "Save swapping is disabled. Enable it explicitly in Save Swapper settings first."
        case .invalidProfileName: return "Profile names must contain 1–48 letters, numbers, spaces, dots, underscores or hyphens."
        case .profileNotFound: return "The selected save profile does not exist."
        case .duplicateProfileName: return "A save profile with that name already exists."
        case .saveDirectoryUnavailable: return "The supplied directory must contain both regular Geometry Dash save files."
        case .unsafeStorageLayout: return "The save directory overlaps GVS profile storage. Choose a separate directory."
        case .transactionFailed(let message): return "Save swap failed and rollback was attempted: \(message)"
        }
    }
}

/// Explicit, optional save-profile switching. Only the two Geometry Dash save
/// files are copied or replaced; unrelated files in the host directory remain untouched.
public struct GVSSaveSwapper: Sendable {
    public let rootURL: URL
    private let fileManager: FileManager
    private static let saveFileNames = ["CCGameManager.dat", "CCLocalLevels.dat"]
    private var settingsURL: URL { rootURL.appendingPathComponent("save-swapper.json") }
    private var profilesURL: URL { rootURL.appendingPathComponent("SaveProfiles", isDirectory: true) }
    private var backupsURL: URL { rootURL.appendingPathComponent("SaveSwapBackups", isDirectory: true) }

    public init(rootURL: URL, fileManager: FileManager = .default) {
        self.rootURL = rootURL
        self.fileManager = fileManager
    }

    public func settings() throws -> GVSSaveSwapperSettings {
        guard fileManager.fileExists(atPath: settingsURL.path) else { return GVSSaveSwapperSettings() }
        let value = try JSONDecoder().decode(GVSSaveSwapperSettings.self, from: Data(contentsOf: settingsURL))
        guard value.schemaVersion == 1 else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Unsupported save-swapper schema."))
        }
        return value
    }

    public func setEnabled(_ enabled: Bool) throws {
        var value = try settings()
        value.isEnabled = enabled
        try persist(value)
    }

    public func profiles() throws -> [GVSSaveProfile] {
        try settings().profiles.sorted { $0.createdAt < $1.createdAt }
    }

    public func createProfile(named name: String, copyingCurrentSaveFrom saveDirectoryURL: URL) throws -> GVSSaveProfile {
        let normalized = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: " ._-"))
        guard !normalized.isEmpty, normalized.count <= 48,
              normalized.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            throw GVSSaveSwapperError.invalidProfileName
        }
        var value = try settings()
        guard !value.profiles.contains(where: { $0.name.caseInsensitiveCompare(normalized) == .orderedSame }) else {
            throw GVSSaveSwapperError.duplicateProfileName
        }
        try validateSaveDirectory(saveDirectoryURL)
        try fileManager.createDirectory(at: profilesURL, withIntermediateDirectories: true)
        let profile = GVSSaveProfile(name: normalized)
        let destination = profilesURL.appendingPathComponent(profile.id.uuidString, isDirectory: true)
        do {
            try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)
            for name in Self.saveFileNames {
                try fileManager.copyItem(
                    at: saveDirectoryURL.appendingPathComponent(name),
                    to: destination.appendingPathComponent(name)
                )
            }
            value.profiles.append(profile)
            try persist(value)
        } catch {
            try? fileManager.removeItem(at: destination)
            throw error
        }
        return profile
    }

    public func renameProfile(_ profileID: UUID, to name: String) throws {
        let normalized = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: " ._-"))
        guard !normalized.isEmpty, normalized.count <= 48,
              normalized.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { throw GVSSaveSwapperError.invalidProfileName }
        var value = try settings()
        guard let index = value.profiles.firstIndex(where: { $0.id == profileID }) else { throw GVSSaveSwapperError.profileNotFound }
        guard !value.profiles.contains(where: { $0.id != profileID && $0.name.caseInsensitiveCompare(normalized) == .orderedSame }) else {
            throw GVSSaveSwapperError.duplicateProfileName
        }
        value.profiles[index].name = normalized
        try persist(value)
    }

    public func deleteProfile(_ profileID: UUID) throws {
        var value = try settings()
        guard value.profiles.contains(where: { $0.id == profileID }) else { throw GVSSaveSwapperError.profileNotFound }
        let directory = profilesURL.appendingPathComponent(profileID.uuidString, isDirectory: true)
        if fileManager.fileExists(atPath: directory.path) { try fileManager.removeItem(at: directory) }
        value.profiles.removeAll { $0.id == profileID }
        if value.activeProfileID == profileID { value.activeProfileID = nil }
        try persist(value)
    }

    public func backups() throws -> [GVSSaveBackup] {
        guard fileManager.fileExists(atPath: backupsURL.path) else { return [] }
        return try fileManager.contentsOfDirectory(at: backupsURL, includingPropertiesForKeys: [.creationDateKey], options: [.skipsHiddenFiles])
            .filter { url in
                var isDirectory: ObjCBool = false
                return fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
                    && Self.saveFileNames.allSatisfy { fileManager.fileExists(atPath: url.appendingPathComponent($0).path) }
            }
            .map { url in
                let metadataURL = url.appendingPathComponent("metadata.json")
                let date = (try? JSONDecoder().decode(Date.self, from: Data(contentsOf: metadataURL)))
                    ?? (try? url.resourceValues(forKeys: [.creationDateKey]).creationDate)
                    ?? Date(timeIntervalSince1970: 0)
                return GVSSaveBackup(id: url.lastPathComponent, createdAt: date)
            }
            .sorted { $0.createdAt > $1.createdAt }
    }

    public func createBackup(from saveDirectoryURL: URL) throws -> GVSSaveBackup {
        try validateSaveDirectory(saveDirectoryURL)
        try fileManager.createDirectory(at: backupsURL, withIntermediateDirectories: true)
        let id = "\(Int(Date().timeIntervalSince1970))-\(UUID().uuidString)"
        let destination = backupsURL.appendingPathComponent(id, isDirectory: true)
        try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)
        do {
            for name in Self.saveFileNames {
                try fileManager.copyItem(at: saveDirectoryURL.appendingPathComponent(name), to: destination.appendingPathComponent(name))
            }
            try JSONEncoder().encode(Date()).write(to: destination.appendingPathComponent("metadata.json"), options: .atomic)
        } catch {
            try? fileManager.removeItem(at: destination)
            throw error
        }
        return GVSSaveBackup(id: id, createdAt: Date())
    }

    public func restoreBackup(_ backupID: String, at saveDirectoryURL: URL) throws {
        guard URL(fileURLWithPath: backupID).lastPathComponent == backupID,
              !backupID.contains(".."), !backupID.contains("/"), !backupID.contains("\\") else {
            throw CocoaError(.fileReadInvalidFileName)
        }
        guard try settings().isEnabled else { throw GVSSaveSwapperError.disabled }
        try validateSaveDirectory(saveDirectoryURL)
        let source = backupsURL.appendingPathComponent(backupID, isDirectory: true)
        try validateProfileDirectory(source)
        _ = try createBackup(from: saveDirectoryURL)
        try replaceSaveFiles(from: source, to: saveDirectoryURL)
        var value = try settings()
        value.activeProfileID = nil
        try persist(value)
    }

    public func activateProfile(_ profileID: UUID, at saveDirectoryURL: URL) throws {
        var value = try settings()
        guard value.isEnabled else { throw GVSSaveSwapperError.disabled }
        guard value.profiles.contains(where: { $0.id == profileID }) else { throw GVSSaveSwapperError.profileNotFound }
        try validateSaveDirectory(saveDirectoryURL)

        let source = profilesURL.appendingPathComponent(profileID.uuidString, isDirectory: true)
        try validateProfileDirectory(source)

        let staging = saveDirectoryURL.appendingPathComponent(".gvs-save-stage-\(UUID().uuidString)", isDirectory: true)
        let previous = saveDirectoryURL.appendingPathComponent(".gvs-save-previous-\(UUID().uuidString)", isDirectory: true)
        let backup = backupsURL.appendingPathComponent("\(Int(Date().timeIntervalSince1970))-" + UUID().uuidString, isDirectory: true)

        do {
            try fileManager.createDirectory(at: staging, withIntermediateDirectories: true)
            try fileManager.createDirectory(at: previous, withIntermediateDirectories: true)
            try fileManager.createDirectory(at: backup, withIntermediateDirectories: true)
            for name in Self.saveFileNames {
                let current = saveDirectoryURL.appendingPathComponent(name)
                try fileManager.copyItem(at: current, to: backup.appendingPathComponent(name))
                try fileManager.copyItem(at: source.appendingPathComponent(name), to: staging.appendingPathComponent(name))
            }
            try JSONEncoder().encode(Date()).write(to: backup.appendingPathComponent("metadata.json"), options: .atomic)

            for name in Self.saveFileNames {
                try fileManager.moveItem(
                    at: saveDirectoryURL.appendingPathComponent(name),
                    to: previous.appendingPathComponent(name)
                )
            }
            do {
                for name in Self.saveFileNames {
                    try fileManager.moveItem(
                        at: staging.appendingPathComponent(name),
                        to: saveDirectoryURL.appendingPathComponent(name)
                    )
                }
                value.activeProfileID = profileID
                try persist(value)
            } catch {
                restoreFiles(from: previous, to: saveDirectoryURL)
                throw error
            }
            try? fileManager.removeItem(at: previous)
            try? fileManager.removeItem(at: staging)
        } catch {
            restoreFiles(from: previous, to: saveDirectoryURL)
            try? fileManager.removeItem(at: staging)
            try? fileManager.removeItem(at: previous)
            throw GVSSaveSwapperError.transactionFailed(error.localizedDescription)
        }
    }

    public func profileDirectory(for profileID: UUID) throws -> URL {
        guard try settings().profiles.contains(where: { $0.id == profileID }) else {
            throw GVSSaveSwapperError.profileNotFound
        }
        return profilesURL.appendingPathComponent(profileID.uuidString, isDirectory: true)
    }

    private func replaceSaveFiles(from source: URL, to destination: URL) throws {
        let staging = destination.appendingPathComponent(".gvs-restore-stage-\(UUID().uuidString)", isDirectory: true)
        let previous = destination.appendingPathComponent(".gvs-restore-previous-\(UUID().uuidString)", isDirectory: true)
        do {
            try fileManager.createDirectory(at: staging, withIntermediateDirectories: true)
            try fileManager.createDirectory(at: previous, withIntermediateDirectories: true)
            for name in Self.saveFileNames {
                try fileManager.copyItem(at: source.appendingPathComponent(name), to: staging.appendingPathComponent(name))
                try fileManager.moveItem(at: destination.appendingPathComponent(name), to: previous.appendingPathComponent(name))
            }
            do {
                for name in Self.saveFileNames {
                    try fileManager.moveItem(at: staging.appendingPathComponent(name), to: destination.appendingPathComponent(name))
                }
            } catch {
                restoreFiles(from: previous, to: destination)
                throw error
            }
            try? fileManager.removeItem(at: previous)
            try? fileManager.removeItem(at: staging)
        } catch {
            restoreFiles(from: previous, to: destination)
            try? fileManager.removeItem(at: previous)
            try? fileManager.removeItem(at: staging)
            throw GVSSaveSwapperError.transactionFailed(error.localizedDescription)
        }
    }

    private func validateSaveDirectory(_ url: URL) throws {
        var isDirectory: ObjCBool = false
        guard url.isFileURL,
              fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw GVSSaveSwapperError.saveDirectoryUnavailable
        }
        try validateProfileDirectory(url)
        let savePath = url.standardizedFileURL.path
        let storagePath = rootURL.standardizedFileURL.path
        guard savePath != storagePath,
              !storagePath.hasPrefix(savePath.hasSuffix("/") ? savePath : savePath + "/"),
              !savePath.hasPrefix(storagePath.hasSuffix("/") ? storagePath : storagePath + "/") else {
            throw GVSSaveSwapperError.unsafeStorageLayout
        }
    }

    private func validateProfileDirectory(_ url: URL) throws {
        for name in Self.saveFileNames {
            let fileURL = url.appendingPathComponent(name)
            guard let attributes = try? fileManager.attributesOfItem(atPath: fileURL.path),
                  attributes[.type] as? FileAttributeType == .typeRegular else {
                throw GVSSaveSwapperError.saveDirectoryUnavailable
            }
        }
    }

    private func restoreFiles(from previous: URL, to destination: URL) {
        for name in Self.saveFileNames {
            let saved = previous.appendingPathComponent(name)
            guard fileManager.fileExists(atPath: saved.path) else { continue }
            let current = destination.appendingPathComponent(name)
            try? fileManager.removeItem(at: current)
            try? fileManager.moveItem(at: saved, to: current)
        }
    }

    private func persist(_ value: GVSSaveSwapperSettings) throws {
        try fileManager.createDirectory(at: rootURL, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(value).write(to: settingsURL, options: .atomic)
    }
}
