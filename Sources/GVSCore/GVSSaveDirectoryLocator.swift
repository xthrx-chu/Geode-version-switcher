import Foundation

@objc(GVSSaveDirectoryLocator)
public final class GVSSaveDirectoryLocator: NSObject {
    @objc(locateInDataRoot:)
    public static func locate(in dataRoot: URL) -> URL? {
        guard dataRoot.isFileURL else { return nil }
        let candidates = [
            "GeometryDash/Documents",
            "Documents",
            "Library/Application Support/GeometryDash",
            ""
        ]
        let fileManager = FileManager.default
        for relativePath in candidates {
            let directory = relativePath.isEmpty
                ? dataRoot.standardizedFileURL
                : dataRoot.appendingPathComponent(relativePath, isDirectory: true).standardizedFileURL
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: directory.path, isDirectory: &isDirectory),
                  isDirectory.boolValue else {
                continue
            }
            let hasBothSaveFiles = ["CCGameManager.dat", "CCLocalLevels.dat"].allSatisfy { name in
                let path = directory.appendingPathComponent(name).path
                guard let attributes = try? fileManager.attributesOfItem(atPath: path) else {
                    return false
                }
                return attributes[.type] as? FileAttributeType == .typeRegular
            }
            if hasBothSaveFiles {
                return directory
            }
        }
        return nil
    }
}
