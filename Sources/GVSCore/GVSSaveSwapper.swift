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

public struct GVSSaveSwapperSettings: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    /// Defaults to false. Save switching is never activated implicitly.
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
        case .saveDirectoryUnavailable: return "The supplied Geometry Dash save directory is unavailable or is not a directory."
        case .unsafeStorageLayout: return "The save directory overlaps GVS profile storage. Choose a separate directory."
        case .transactionFailed(let message): return "Save swap failed and rollback was attempted: \(message)"
        }
    }
}

/// Explicit, optional save-profile switching. It is deliberately independent of
/// game-version selection and defaults to disabled. The host supplies the exact
/// save directory URL it owns; GVS never guesses another app's sandbox path.
public struct GVSSaveSwapper: Sendable {
    public let rootURL: URL
    private let fileManager: FileManager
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

    /// Opt-in switch. Turning it off does not alter the currently active save.
    public func setEnabled(_ enabled: Bool) throws {
        var value = try settings()
        value.isEnabled = enabled
        try persist(value)
    }

    public func profiles() throws -> [GVSSaveProfile] {
        try settings().profiles.sorted { $0.createdAt < $1.createdAt }
    }

    /// Creates a named profile by copying the currently accessible save directory.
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
        try fileManager.copyItem(at: saveDirectoryURL, to: destination)
        value.profiles.append(profile)
        do { try persist(value) }
        catch {
            try? fileManager.removeItem(at: destination)
            throw error
        }
        return profile
    }

    /// Explicitly replaces the supplied save directory with the chosen profile.
    /// A timestamped copy of the current save is made before the atomic swap.
    public func activateProfile(_ profileID: UUID, at saveDirectoryURL: URL) throws {
        var value = try settings()
        guard value.isEnabled else { throw GVSSaveSwapperError.disabled }
        guard value.profiles.contains(where: { $0.id == profileID }) else { throw GVSSaveSwapperError.profileNotFound }
        try validateSaveDirectory(saveDirectoryURL)

        let source = profilesURL.appendingPathComponent(profileID.uuidString, isDirectory: true)
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: source.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw GVSSaveSwapperError.profileNotFound
        }

        let parent = saveDirectoryURL.deletingLastPathComponent()
        let staging = parent.appendingPathComponent(".gvs-save-stage-\(UUID().uuidString)", isDirectory: true)
        let previous = parent.appendingPathComponent(".gvs-save-previous-\(UUID().uuidString)", isDirectory: true)
        let backup = backupsURL.appendingPathComponent("\(Int(Date().timeIntervalSince1970))-" + UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: parent, withIntermediateDirectories: true)

        do {
            try fileManager.createDirectory(at: backupsURL, withIntermediateDirectories: true)
            try fileManager.copyItem(at: saveDirectoryURL, to: backup)
            try fileManager.copyItem(at: source, to: staging)
            try fileManager.moveItem(at: saveDirectoryURL, to: previous)
            do {
                try fileManager.moveItem(at: staging, to: saveDirectoryURL)
            } catch {
                try? fileManager.moveItem(at: previous, to: saveDirectoryURL)
                throw error
            }
            value.activeProfileID = profileID
            try persist(value)
            try? fileManager.removeItem(at: previous)
        } catch {
            try? fileManager.removeItem(at: staging)
            if fileManager.fileExists(atPath: previous.path) {
                try? fileManager.removeItem(at: saveDirectoryURL)
                try? fileManager.moveItem(at: previous, to: saveDirectoryURL)
            }
            throw GVSSaveSwapperError.transactionFailed(error.localizedDescription)
        }
    }

    /// Exposes a profile's stored copy for read-only preview/export by the host.
    public func profileDirectory(for profileID: UUID) throws -> URL {
        guard try settings().profiles.contains(where: { $0.id == profileID }) else {
            throw GVSSaveSwapperError.profileNotFound
        }
        return profilesURL.appendingPathComponent(profileID.uuidString, isDirectory: true)
    }

    private func validateSaveDirectory(_ url: URL) throws {
        var isDirectory: ObjCBool = false
        guard url.isFileURL,
              fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw GVSSaveSwapperError.saveDirectoryUnavailable
        }
        let savePath = url.standardizedFileURL.path
        let storagePath = rootURL.standardizedFileURL.path
        guard savePath != storagePath,
              !storagePath.hasPrefix(savePath.hasSuffix("/") ? savePath : savePath + "/"),
              !savePath.hasPrefix(storagePath.hasSuffix("/") ? storagePath : storagePath + "/") else {
            throw GVSSaveSwapperError.unsafeStorageLayout
        }
    }

    private func persist(_ value: GVSSaveSwapperSettings) throws {
        try fileManager.createDirectory(at: rootURL, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(value).write(to: settingsURL, options: .atomic)
    }
}
