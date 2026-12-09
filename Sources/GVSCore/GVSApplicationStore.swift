import Foundation
import ZIPFoundation

public enum GVSApplicationStoreError: Error, LocalizedError {
    case unreadableArchive, applicationNotFound, unsafeArchiveEntry(String)
    case unsupportedEntryType(String), destinationAlreadyExists, invalidExistingApplication

    public var errorDescription: String? {
        switch self {
        case .unreadableArchive: return "The source IPA could not be opened."
        case .applicationNotFound: return "The IPA must contain exactly one Payload/*.app/Info.plist."
        case .unsafeArchiveEntry(let path): return "Unsafe archive path: \(path)"
        case .unsupportedEntryType(let path): return "Unsupported archive entry: \(path)"
        case .destinationAlreadyExists: return "This versioned .app bundle already exists; it will not be overwritten."
        case .invalidExistingApplication: return "The existing versioned .app bundle is incomplete or does not match its registered version."
        }
    }
}

/// Extracts a validated IPA application bundle into the Geode Applications folder.
/// The Geode host must supply a directory URL it owns and can write to.
public struct GVSApplicationStore: Sendable {
    public let geodeDirectoryURL: URL
    private let fileManager: FileManager

    public init(geodeDirectoryURL: URL, fileManager: FileManager = .default) {
        self.geodeDirectoryURL = geodeDirectoryURL
        self.fileManager = fileManager
    }

    public var applicationsDirectoryURL: URL {
        geodeDirectoryURL.appendingPathComponent("Applications", isDirectory: true)
    }

    public func applicationURL(version: String, installationID: UUID) -> URL {
        applicationsDirectoryURL.appendingPathComponent(
            Self.applicationDirectoryName(version: version, installationID: installationID),
            isDirectory: true
        )
    }

    public static func applicationDirectoryName(version: String, installationID: UUID) -> String {
        let versionPart = String(version.unicodeScalars.map {
            CharacterSet.alphanumerics.contains($0) || $0 == "." || $0 == "-" ? Character($0) : "-"
        })
        return "\(versionPart)-\(installationID.uuidString.lowercased()).app"
    }

    public func stageApplication(from ipaURL: URL, version: String, installationID: UUID) throws -> URL {
        let archive: Archive
        do { archive = try Archive(url: ipaURL, accessMode: .read) }
        catch { throw GVSApplicationStoreError.unreadableArchive }

        let entries = Array(archive)
        let info = entries.filter { $0.path.hasPrefix("Payload/") && $0.path.hasSuffix(".app/Info.plist") }
        guard info.count == 1, let infoEntry = info.first else { throw GVSApplicationStoreError.applicationNotFound }
        let appRoot = String(infoEntry.path.dropLast("Info.plist".count))
        let destination = applicationURL(version: version, installationID: installationID)
        if fileManager.fileExists(atPath: destination.path) {
            let infoURL = destination.appendingPathComponent("Info.plist")
            guard let data = try? Data(contentsOf: infoURL),
                  let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
                  plist["CFBundleIdentifier"] as? String == "com.robtop.geometryjump",
                  (plist["CFBundleShortVersionString"] as? String ?? plist["CFBundleVersion"] as? String) == version,
                  let executable = plist["CFBundleExecutable"] as? String,
                  !executable.contains("/"),
                  !executable.contains("\\"),
                  executable != ".",
                  executable != "..",
                  fileManager.fileExists(atPath: destination.appendingPathComponent(executable).path) else {
                throw GVSApplicationStoreError.destinationAlreadyExists
            }
            return destination
        }

        try fileManager.createDirectory(at: applicationsDirectoryURL, withIntermediateDirectories: true)
        let staging = applicationsDirectoryURL.appendingPathComponent(".gvs-stage-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: staging, withIntermediateDirectories: true)
        do {
            for entry in entries where entry.path.hasPrefix(appRoot) {
                let relative = String(entry.path.dropFirst(appRoot.count))
                if relative.isEmpty { continue }
                let parts = relative.split(separator: "/", omittingEmptySubsequences: true)
                guard !relative.hasPrefix("/"), !relative.contains("\\"),
                      !parts.contains(".."), !parts.contains(".") else {
                    throw GVSApplicationStoreError.unsafeArchiveEntry(entry.path)
                }
                guard entry.type != .symlink else { throw GVSApplicationStoreError.unsupportedEntryType(entry.path) }
                let target = parts.reduce(staging) { $0.appendingPathComponent(String($1)) }
                if entry.type == .directory {
                    try fileManager.createDirectory(at: target, withIntermediateDirectories: true)
                } else if entry.type == .file {
                    try fileManager.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try archive.extract(entry, to: target)
                } else {
                    throw GVSApplicationStoreError.unsupportedEntryType(entry.path)
                }
            }
            guard fileManager.fileExists(atPath: staging.appendingPathComponent("Info.plist").path) else {
                throw GVSApplicationStoreError.applicationNotFound
            }
            try fileManager.moveItem(at: staging, to: destination)
            return destination
        } catch {
            try? fileManager.removeItem(at: staging)
            throw error
        }
    }
}
