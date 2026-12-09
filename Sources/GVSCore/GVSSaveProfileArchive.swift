import Foundation
import ZIPFoundation

public enum GVSSaveProfileArchiveError: Error, LocalizedError {
    case invalidArchive
    case invalidContents
    case fileTooLarge

    public var errorDescription: String? {
        switch self {
        case .invalidArchive: return "The selected file is not a valid GVS save-profile archive."
        case .invalidContents: return "A save archive must contain exactly CCGameManager.dat and CCLocalLevels.dat."
        case .fileTooLarge: return "The save archive exceeds the supported size limit."
        }
    }
}

public extension GVSSaveSwapper {
    func exportProfile(_ profileID: UUID, to destinationURL: URL) throws {
        let directory = try profileDirectory(for: profileID)
        guard let archive = Archive(url: destinationURL, accessMode: .create) else {
            throw GVSSaveProfileArchiveError.invalidArchive
        }
        for name in ["CCGameManager.dat", "CCLocalLevels.dat"] {
            let file = directory.appendingPathComponent(name)
            let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
            let size = (attributes[.size] as? NSNumber)?.int64Value ?? 0
            guard size <= 128 * 1024 * 1024 else { throw GVSSaveProfileArchiveError.fileTooLarge }
            try archive.addEntry(with: name, fileURL: file, compressionMethod: .deflate)
        }
    }

    func importProfile(from archiveURL: URL, named name: String) throws -> GVSSaveProfile {
        guard let archive = Archive(url: archiveURL, accessMode: .read) else {
            throw GVSSaveProfileArchiveError.invalidArchive
        }
        let entries = Array(archive)
        guard entries.count == 2 else { throw GVSSaveProfileArchiveError.invalidContents }
        let expected = Set(["CCGameManager.dat", "CCLocalLevels.dat"])
        var contents: [String: Data] = [:]
        var total: UInt64 = 0
        for entry in entries {
            guard entry.type == .file, expected.contains(entry.path), contents[entry.path] == nil else {
                throw GVSSaveProfileArchiveError.invalidContents
            }
            guard entry.uncompressedSize <= 128 * 1024 * 1024 else {
                throw GVSSaveProfileArchiveError.fileTooLarge
            }
            total += UInt64(entry.uncompressedSize)
            guard total <= 256 * 1024 * 1024 else { throw GVSSaveProfileArchiveError.fileTooLarge }
            var data = Data()
            var exceededLimit = false
            try archive.extract(entry) { chunk in
                guard data.count <= 128 * 1024 * 1024 - chunk.count else { exceededLimit = true; return }
                data.append(chunk)
            }
            guard !exceededLimit, UInt64(data.count) == UInt64(entry.uncompressedSize) else {
                throw GVSSaveProfileArchiveError.invalidArchive
            }
            contents[entry.path] = data
        }
        guard Set(contents.keys) == expected else { throw GVSSaveProfileArchiveError.invalidContents }
        let staging = FileManager.default.temporaryDirectory.appendingPathComponent("GVS-import-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: staging) }
        for fileName in expected {
            try contents[fileName]!.write(to: staging.appendingPathComponent(fileName), options: .atomic)
        }
        return try createProfile(named: name, copyingCurrentSaveFrom: staging)
    }
}
