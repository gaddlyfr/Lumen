import XCTest
@testable import Lumen

final class ScreenSaverInstallerTests: XCTestCase {
    func testInstallReplaceAndUninstallInTemporaryDirectory() throws {
        let base = FileManager.default.temporaryDirectory.appending(path: "SaverTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: base) }
        // Udawany pakiet wygaszacza z wersją 1.1.0.
        let source = base.appending(path: "src/Lumen.saver")
        try FileManager.default.createDirectory(at: source.appending(path: "Contents"), withIntermediateDirectories: true)
        let plist: [String: Any] = ["CFBundleIdentifier": "com.local.lumen.saver", "CFBundleShortVersionString": "1.1.0", "CFBundlePackageType": "BNDL"]
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0).write(to: source.appending(path: "Contents/Info.plist"))
        try "x".write(to: source.appending(path: "Contents/plik"), atomically: true, encoding: .utf8)
        setxattr(source.path, "com.apple.quarantine", "0081;0;Safari;", 14, 0, XATTR_NOFOLLOW)

        let installer = ScreenSaverInstaller(bundled: source, destinationDirectory: base.appending(path: "Screen Savers"))
        XCTAssertFalse(installer.isInstalled)
        try installer.install()
        XCTAssertTrue(installer.isInstalled)
        XCTAssertEqual(installer.installedVersion, "1.1.0")
        XCTAssertFalse(installer.needsUpdate)
        XCTAssertEqual(getxattr(installer.installedURL.path, "com.apple.quarantine", nil, 0, 0, XATTR_NOFOLLOW), -1, "Kwarantanna usunięta")

        try installer.install() // ponowna instalacja podmienia bez błędu
        XCTAssertTrue(installer.isInstalled)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: installer.destinationDirectory.path).filter { !$0.hasPrefix(".") }, ["Lumen.saver"])
    }

    /// Po podmianie wygaszacza w tej samej sesji wersja ma być nowa, nawet gdy stara była już odczytana
    /// (Bundle(url:) trzyma ją w pamięci — wtedy zostawał przycisk „Zaktualizuj”).
    func testInstalledVersionIsFreshAfterUpdateInSameSession() throws {
        let base = FileManager.default.temporaryDirectory.appending(path: "SaverTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: base) }
        func makeSaver(_ version: String) throws -> URL {
            let saver = base.appending(path: "src-\(version)/Lumen.saver")
            try FileManager.default.createDirectory(at: saver.appending(path: "Contents"), withIntermediateDirectories: true)
            let plist: [String: Any] = ["CFBundleIdentifier": "com.local.lumen.saver", "CFBundleShortVersionString": version,
                                        "CFBundlePackageType": "BNDL"]
            try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
                .write(to: saver.appending(path: "Contents/Info.plist"))
            return saver
        }
        let destination = base.appending(path: "Screen Savers")
        let old = ScreenSaverInstaller(bundled: try makeSaver("1.0.0"), destinationDirectory: destination)
        try old.install()
        _ = Bundle(url: old.installedURL)?.infoDictionary // wcześniejszy odczyt w tej samej sesji
        XCTAssertEqual(old.installedVersion, "1.0.0")

        let new = ScreenSaverInstaller(bundled: try makeSaver("1.1.0"), destinationDirectory: destination)
        XCTAssertTrue(new.needsUpdate)
        try new.install()
        XCTAssertEqual(new.installedVersion, "1.1.0")
        XCTAssertFalse(new.needsUpdate)
    }

    func testMissingBundleReportsError() {
        let installer = ScreenSaverInstaller(bundled: URL(fileURLWithPath: "/nonexistent/Lumen.saver"),
                                             destinationDirectory: FileManager.default.temporaryDirectory)
        XCTAssertThrowsError(try installer.install())
    }

    func testAppContainsSaver() throws {
        let saver = try XCTUnwrap(Bundle.main.resourceURL?.appending(path: "Lumen.saver"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: saver.path), "Wygaszacz wbudowany w aplikację")
        XCTAssertEqual(Bundle(url: saver)?.object(forInfoDictionaryKey: "NSPrincipalClass") as? String, "LumenSaver.LumenSaverView")
    }
}
