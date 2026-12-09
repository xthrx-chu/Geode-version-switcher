import XCTest
@testable import GVSCore

final class GVSSaveSwapperTests: XCTestCase {
    func testSaveSwapperDefaultsDisabledAndVersionSelectionDoesNotEnableIt() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let swapper = GVSSaveSwapper(rootURL: root)
        XCTAssertFalse(try swapper.settings().isEnabled)
        XCTAssertTrue(try swapper.profiles().isEmpty)
    }

    func testCreateAndActivateProfileOnlyAfterExplicitOptIn() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let saves = root.appendingPathComponent("GameDocuments", isDirectory: true)
        try FileManager.default.createDirectory(at: saves, withIntermediateDirectories: true)
        try Data("current-manager".utf8).write(to: saves.appendingPathComponent("CCGameManager.dat"))
        try Data("current-levels".utf8).write(to: saves.appendingPathComponent("CCLocalLevels.dat"))
        try Data("keep-me".utf8).write(to: saves.appendingPathComponent("unrelated.txt"))

        let swapper = GVSSaveSwapper(rootURL: root.appendingPathComponent("GVS", isDirectory: true))
        let profile = try swapper.createProfile(named: "Before update", copyingCurrentSaveFrom: saves)
        try Data("new-manager".utf8).write(to: saves.appendingPathComponent("CCGameManager.dat"))
        try Data("new-levels".utf8).write(to: saves.appendingPathComponent("CCLocalLevels.dat"))

        XCTAssertThrowsError(try swapper.activateProfile(profile.id, at: saves)) { error in
            XCTAssertEqual((error as? GVSSaveSwapperError)?.localizedDescription, GVSSaveSwapperError.disabled.localizedDescription)
        }

        try swapper.setEnabled(true)
        try swapper.activateProfile(profile.id, at: saves)
        XCTAssertEqual(try String(contentsOf: saves.appendingPathComponent("CCGameManager.dat"), encoding: .utf8), "current-manager")
        XCTAssertEqual(try String(contentsOf: saves.appendingPathComponent("CCLocalLevels.dat"), encoding: .utf8), "current-levels")
        XCTAssertEqual(try String(contentsOf: saves.appendingPathComponent("unrelated.txt"), encoding: .utf8), "keep-me")
        let backups = root.appendingPathComponent("GVS/SaveSwapBackups")
        let backupFiles = try FileManager.default.contentsOfDirectory(atPath: backups.path)
        XCTAssertEqual(backupFiles.count, 1)
        let backupDirectory = backups.appendingPathComponent(try XCTUnwrap(backupFiles.first), isDirectory: true)
        XCTAssertTrue(FileManager.default.fileExists(atPath: backupDirectory.appendingPathComponent("CCGameManager.dat").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: backupDirectory.appendingPathComponent("CCLocalLevels.dat").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: backupDirectory.appendingPathComponent("unrelated.txt").path))
    }

    func testDisablingDoesNotChangeCurrentSave() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let saves = root.appendingPathComponent("Saves", isDirectory: true)
        try FileManager.default.createDirectory(at: saves, withIntermediateDirectories: true)
        try Data("save".utf8).write(to: saves.appendingPathComponent("data"))
        let swapper = GVSSaveSwapper(rootURL: root.appendingPathComponent("GVS"))
        try swapper.setEnabled(true)
        try swapper.setEnabled(false)
        XCTAssertEqual(try String(contentsOf: saves.appendingPathComponent("data"), encoding: .utf8), "save")
    }
}
