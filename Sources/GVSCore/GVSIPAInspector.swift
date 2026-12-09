import Foundation
import CryptoKit
import ZIPFoundation

public enum GVSIPAInspectionError: Error, LocalizedError {
    case unreadableArchive, archiveTooLarge, tooManyEntries, unsafeEntry(String)
    case missingApplication, invalidInfoPlist, wrongBundleIdentifier(String)
    case missingExecutable, executableTooLarge, unsupportedMachO, unsupportedArchitecture

    public var errorDescription: String? {
        switch self {
        case .unreadableArchive: return "The selected file is not a readable IPA/ZIP archive."
        case .archiveTooLarge: return "The IPA exceeds the configured uncompressed-size limit."
        case .tooManyEntries: return "The IPA contains too many archive entries."
        case .unsafeEntry(let path): return "The IPA contains an unsafe archive path: \(path)"
        case .missingApplication: return "No Payload/*.app application was found."
        case .invalidInfoPlist: return "The application Info.plist is missing or invalid."
        case .wrongBundleIdentifier(let identifier): return "Unexpected bundle identifier: \(identifier)"
        case .missingExecutable: return "The application executable is missing."
        case .executableTooLarge: return "The executable exceeds the inspection size limit."
        case .unsupportedMachO: return "The executable has an unsupported or unrecognised Mach-O header."
        case .unsupportedArchitecture: return "The IPA does not contain an iOS arm64 executable."
        }
    }
}

public struct GVSIPAInspection: Sendable {
    public let gameVersion: String
    public let buildVersion: String?
    public let bundleIdentifier: String
    public let executableName: String
    public let architectures: [String]
    public let sha256: String
    public let originalFileName: String
}

public struct GVSIPAInspector {
    public var expectedBundleIdentifier: String
    public var maximumUncompressedBytes: UInt64
    public var maximumEntryCount: Int
    public var maximumExecutableBytes: UInt64

    public init(
        expectedBundleIdentifier: String = "com.robtop.geometryjump",
        maximumUncompressedBytes: UInt64 = 4 * 1_024 * 1_024 * 1_024,
        maximumEntryCount: Int = 100_000,
        maximumExecutableBytes: UInt64 = 128 * 1_024 * 1_024
    ) {
        self.expectedBundleIdentifier = expectedBundleIdentifier
        self.maximumUncompressedBytes = maximumUncompressedBytes
        self.maximumEntryCount = maximumEntryCount
        self.maximumExecutableBytes = maximumExecutableBytes
    }

    public func inspect(_ url: URL) throws -> GVSIPAInspection {
        guard url.isFileURL else { throw GVSIPAInspectionError.unreadableArchive }
        let archive: Archive
        do {
            archive = try Archive(url: url, accessMode: .read)
        } catch {
            throw GVSIPAInspectionError.unreadableArchive
        }

        let entries = Array(archive)
        guard entries.count <= maximumEntryCount else { throw GVSIPAInspectionError.tooManyEntries }

        var total: UInt64 = 0
        for entry in entries {
            let path = entry.path
            if path.hasPrefix("/") || path.contains("\\") ||
                path.split(separator: "/", omittingEmptySubsequences: false).contains("..") {
                throw GVSIPAInspectionError.unsafeEntry(path)
            }
            let size = UInt64(max(0, entry.uncompressedSize))
            let (next, overflow) = total.addingReportingOverflow(size)
            guard !overflow, next <= maximumUncompressedBytes else {
                throw GVSIPAInspectionError.archiveTooLarge
            }
            total = next
        }

        let infoEntries = entries.filter {
            $0.path.hasPrefix("Payload/") && $0.path.hasSuffix(".app/Info.plist")
        }
        guard infoEntries.count == 1, let infoEntry = infoEntries.first,
              infoEntry.uncompressedSize <= 2 * 1_024 * 1_024 else {
            throw GVSIPAInspectionError.missingApplication
        }

        let plistData = try extractData(from: infoEntry, archive: archive, limit: 2 * 1_024 * 1_024)
        guard let plist = try PropertyListSerialization.propertyList(from: plistData, options: [], format: nil) as? [String: Any],
              let bundleID = plist["CFBundleIdentifier"] as? String,
              let gameVersion = plist["CFBundleShortVersionString"] as? String,
              !gameVersion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let executable = plist["CFBundleExecutable"] as? String,
              !executable.isEmpty,
              !executable.contains("/"),
              !executable.contains("\\"),
              executable != ".",
              executable != ".." else {
            throw GVSIPAInspectionError.invalidInfoPlist
        }
        guard bundleID == expectedBundleIdentifier else {
            throw GVSIPAInspectionError.wrongBundleIdentifier(bundleID)
        }

        let appRoot = String(infoEntry.path.dropLast("Info.plist".count))
        guard let executableEntry = archive[appRoot + executable] else {
            throw GVSIPAInspectionError.missingExecutable
        }
        guard UInt64(max(0, executableEntry.uncompressedSize)) <= maximumExecutableBytes else {
            throw GVSIPAInspectionError.executableTooLarge
        }
        let executableData = try extractData(from: executableEntry, archive: archive, limit: Int(maximumExecutableBytes))
        let architectures = try Self.machOArchitectures(executableData)
        guard architectures.contains("arm64") else { throw GVSIPAInspectionError.unsupportedArchitecture }
        let digest = SHA256.hash(data: try Data(contentsOf: url, options: [.mappedIfSafe]))
            .map { String(format: "%02x", $0) }.joined()

        return GVSIPAInspection(
            gameVersion: gameVersion,
            buildVersion: plist["CFBundleVersion"] as? String,
            bundleIdentifier: bundleID,
            executableName: executable,
            architectures: architectures,
            sha256: digest,
            originalFileName: url.lastPathComponent
        )
    }

    private func extractData(from entry: Entry, archive: Archive, limit: Int) throws -> Data {
        var result = Data()
        var exceededLimit = false
        _ = try archive.extract(entry) { chunk in
            guard !exceededLimit else { return }
            if chunk.count > limit - result.count {
                exceededLimit = true
                return
            }
            result.append(chunk)
        }
        guard !exceededLimit else { throw GVSIPAInspectionError.archiveTooLarge }
        return result
    }

    private static func machOArchitectures(_ data: Data) throws -> [String] {
        func u32(_ offset: Int, littleEndian: Bool) -> UInt32? {
            guard offset >= 0, offset + 4 <= data.count else { return nil }
            let b0 = UInt32(data[offset])
            let b1 = UInt32(data[offset + 1])
            let b2 = UInt32(data[offset + 2])
            let b3 = UInt32(data[offset + 3])
            if littleEndian {
                return b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)
            }
            return (b0 << 24) | (b1 << 16) | (b2 << 8) | b3
        }
        func name(for cpu: UInt32) -> String? {
            switch cpu {
            case 0x0100000c: return "arm64"
            case 0x0200000c: return "arm64_32"
            case 0x01000007: return "x86_64"
            case 0x0000000c: return "arm"
            default: return nil
            }
        }
        guard data.count >= 8, let magicBE = u32(0, littleEndian: false) else {
            throw GVSIPAInspectionError.unsupportedMachO
        }

        if magicBE == 0xcafebabe || magicBE == 0xcafebabf || magicBE == 0xbebafeca || magicBE == 0xbfbafeca {
            let little = magicBE == 0xbebafeca || magicBE == 0xbfbafeca
            guard let count = u32(4, littleEndian: little), count > 0, count <= 32 else {
                throw GVSIPAInspectionError.unsupportedMachO
            }
            let is64 = magicBE == 0xcafebabf || magicBE == 0xbfbafeca
            let stride = is64 ? 32 : 20
            var result = Set<String>()
            for index in 0..<Int(count) {
                if let cpu = u32(8 + index * stride, littleEndian: little), let architecture = name(for: cpu) {
                    result.insert(architecture)
                }
            }
            guard !result.isEmpty else { throw GVSIPAInspectionError.unsupportedMachO }
            return result.sorted()
        }

        let magicLE = u32(0, littleEndian: true)!
        let little = magicLE == 0xfeedfacf || magicLE == 0xfeedface
        let big = magicBE == 0xfeedfacf || magicBE == 0xfeedface
        guard little || big,
              let cpu = u32(4, littleEndian: little),
              let architecture = name(for: cpu) else {
            throw GVSIPAInspectionError.unsupportedMachO
        }
        return [architecture]
    }
}
