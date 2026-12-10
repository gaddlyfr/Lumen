import AppKit

/// Instaluje wygaszacz Lumen (zawarty w aplikacji) w ~/Library/Screen Savers.
struct ScreenSaverInstaller {
    static let saverName = "Lumen.saver"
    static let settingsURL = URL(string: "x-apple.systempreferences:com.apple.ScreenSaver-Settings.extension")

    var bundled: URL? = Bundle.main.resourceURL?.appending(path: saverName)
    var destinationDirectory: URL = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Screen Savers")

    var installedURL: URL { destinationDirectory.appending(path: Self.saverName) }

    var isInstalled: Bool { FileManager.default.fileExists(atPath: installedURL.path) }

    /// Wersja zainstalowanego wygaszacza (nil = brak).
    var installedVersion: String? { Self.shortVersion(of: installedURL) }

    var bundledVersion: String? { bundled.flatMap(Self.shortVersion(of:)) }

    /// Wersja prosto z `Contents/Info.plist`. Nie przez `Bundle(url:)`: system trzyma obiekt `Bundle`
    /// dla ścieżki do końca działania procesu, więc po podmianie wygaszacza zwracałby starą wersję
    /// (w ustawieniach zostawał wtedy przycisk „Zaktualizuj”).
    static func shortVersion(of bundleURL: URL) -> String? {
        guard let data = try? Data(contentsOf: bundleURL.appending(path: "Contents/Info.plist")),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return nil }
        return plist["CFBundleShortVersionString"] as? String
    }

    var needsUpdate: Bool {
        guard let installedVersion, let bundledVersion else { return false }
        return installedVersion != bundledVersion
    }

    enum InstallError: LocalizedError {
        case missingBundle

        var errorDescription: String? {
            String(localized: "W aplikacji brakuje wygaszacza ekranu. Pobierz Lumen ponownie.")
        }
    }

    /// Kopiuje (lub podmienia) wygaszacz.
    func install() throws {
        guard let bundled, FileManager.default.fileExists(atPath: bundled.path) else { throw InstallError.missingBundle }
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)
        let temporary = destinationDirectory.appending(path: ".\(Self.saverName).\(UUID().uuidString)")
        try fileManager.copyItem(at: bundled, to: temporary)
        // Kopia z pobranej aplikacji dziedziczy kwarantannę — bez jej usunięcia macOS nie załaduje wygaszacza.
        removeQuarantine(temporary)
        if fileManager.fileExists(atPath: installedURL.path) {
            _ = try fileManager.replaceItemAt(installedURL, withItemAt: temporary)
        } else {
            try fileManager.moveItem(at: temporary, to: installedURL)
        }
        LegacyMigration.removeOldSaver(in: destinationDirectory)
    }

    func uninstall() throws {
        if isInstalled { try FileManager.default.trashItem(at: installedURL, resultingItemURL: nil) }
    }

    @MainActor
    static func openSettings() {
        if let settingsURL { NSWorkspace.shared.open(settingsURL) }
    }

    private func removeQuarantine(_ url: URL) {
        let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil)
        var urls = [url]
        while let next = enumerator?.nextObject() as? URL { urls.append(next) }
        for item in urls {
            removexattr(item.path, "com.apple.quarantine", XATTR_NOFOLLOW)
        }
    }
}
