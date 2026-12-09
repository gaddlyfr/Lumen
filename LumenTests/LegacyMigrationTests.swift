import XCTest
@testable import Lumen

final class LegacyMigrationTests: XCTestCase {
    func testSettingsAreCarriedOverOnce() throws {
        let oldSuite = "LumenOld-\(UUID().uuidString)", newSuite = "LumenNew-\(UUID().uuidString)"
        let old = try XCTUnwrap(UserDefaults(suiteName: oldSuite)), new = try XCTUnwrap(UserDefaults(suiteName: newSuite))
        defer { old.removePersistentDomain(forName: oldSuite); new.removePersistentDomain(forName: newSuite) }
        var settings = GlowSettings()
        settings.wallpaperStyle = .crystals
        old.set(try JSONEncoder().encode(settings), forKey: "MacGlow.settings")
        old.set(false, forKey: "checkForUpdates")

        XCTAssertEqual(LegacyMigration.migrateDefaults(from: old, to: new, flag: "flag"), 2)
        let store = MainActor.assumeIsolated { SettingsStore(defaults: new) }
        MainActor.assumeIsolated { XCTAssertEqual(store.settings.wallpaperStyle, .crystals) }
        XCTAssertFalse(new.bool(forKey: "checkForUpdates"))

        old.set(true, forKey: "checkForUpdates")
        XCTAssertEqual(LegacyMigration.migrateDefaults(from: old, to: new, flag: "flag"), 0, "Tylko raz")
    }

    func testOldSaverIsRemoved() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: "LumenSaverTest-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir.appending(path: "MacGlow.saver"), withIntermediateDirectories: true)

        XCTAssertTrue(LegacyMigration.removeOldSaver(in: dir))
        XCTAssertFalse(FileManager.default.fileExists(atPath: dir.appending(path: "MacGlow.saver").path))
        XCTAssertFalse(LegacyMigration.removeOldSaver(in: dir))
    }

    func testIdentifiers() {
        XCTAssertEqual(LegacyMigration.oldBundleID, "com.local.macglow")
        XCTAssertEqual(Bundle.main.bundleIdentifier, "com.local.lumen")
        XCTAssertEqual(ScreenSaverInstaller.saverName, "Lumen.saver")
    }
}
