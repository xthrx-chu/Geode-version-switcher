import XCTest
@testable import GVSCore

final class GVSSaveDirectoryLocatorTests: XCTestCase {
    func testFindsForkSaveDirectoryWhenUnrelatedFilesArePresent() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let saves = root.appendingPathComponent("GeometryDash/Documents", isDirectory: true)
        try FileManager.default.createDirectory(at: saves, withIntermediateDirectories: true)
        try Data("manager".utf8).write(to: saves.appendingPathComponent("CCGameManager.dat"))
        try Data("levels".utf8).write(to: saves.appendingPathComponent("CCLocalLevels.dat"))
        try Data("keep".utf8).write(to: saves.appendingPathComponent("mod-settings.json"))

        XCTAssertEqual(GVSSaveDirectoryLocator.locate(in: root)?.standardizedFileURL, saves.standardizedFileURL)
    }

    func testRejectsDirectoryWhenEitherSaveFileIsMissing() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let saves = root.appendingPathComponent("GeometryDash/Documents", isDirectory: true)
        try FileManager.default.createDirectory(at: saves, withIntermediateDirectories: true)
        try Data("manager".utf8).write(to: saves.appendingPathComponent("CCGameManager.dat"))

        XCTAssertNil(GVSSaveDirectoryLocator.locate(in: root))
    }

    func testFallsBackToDocumentsDirectoryLayout() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let saves = root.appendingPathComponent("Documents", isDirectory: true)
        try FileManager.default.createDirectory(at: saves, withIntermediateDirectories: true)
        try Data("manager".utf8).write(to: saves.appendingPathComponent("CCGameManager.dat"))
        try Data("levels".utf8).write(to: saves.appendingPathComponent("CCLocalLevels.dat"))

        XCTAssertEqual(GVSSaveDirectoryLocator.locate(in: root)?.standardizedFileURL, saves.standardizedFileURL)
    }
}
