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
        try Data("current-save".utf8).write(to: saves.appendingPathComponent("CCGameManager.dat"))

        let swapper = GVSSaveSwapper(rootURL: root.appendingPathComponent("GVS", isDirectory: true))
        let profile = try swapper.createProfile(named: "Before update", copyingCurrentSaveFrom: saves)
        try Data("new-save".utf8).write(to: saves.appendingPathComponent("CCGameManager.dat"))

        XCTAssertThrowsError(try swapper.activateProfile(profile.id, at: saves)) { error in
            XCTAssertEqual((error as? GVSSaveSwapperError)?.localizedDescription, GVSSaveSwapperError.disabled.localizedDescription)
        }

        try swapper.setEnabled(true)
        try swapper.activateProfile(profile.id, at: saves)
        XCTAssertEqual(try String(contentsOf: saves.appendingPathComponent("CCGameManager.dat"), encoding: .utf8), "current-save")
        let backups = root.appendingPathComponent("GVS/SaveSwapBackups")
        let backupFiles = try FileManager.default.contentsOfDirectory(atPath: backups.path)
        XCTAssertEqual(backupFiles.count, 1)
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
