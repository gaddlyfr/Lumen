import Foundation

/// Jednorazowe przeniesienie ustawień z czasów, gdy aplikacja nazywała się „MacGlow” (com.local.macglow, do 1.1.0).
enum LegacyMigration {
    static let oldBundleID = "com.local.macglow"
    static let flagKey = "migratedFromMacGlow"
    /// Klucz w starej domenie → klucz w nowej.
    static let keys = ["MacGlow.settings": "Lumen.settings", "checkForUpdates": "checkForUpdates"]
    static let oldSaverName = "MacGlow.saver"

    /// Kopiuje ustawienia (tylko te, których jeszcze nie ma). Uruchamia się raz.
    @discardableResult
    static func migrateDefaults(from old: UserDefaults?, to new: UserDefaults, flag: String = flagKey) -> Int {
        guard !new.bool(forKey: flag) else { return 0 }
        defer { new.set(true, forKey: flag) }
        guard let old else { return 0 }
        var copied = 0
        for (oldKey, newKey) in keys where new.object(forKey: newKey) == nil {
            if let value = old.object(forKey: oldKey) {
                new.set(value, forKey: newKey)
                copied += 1
            }
        }
        return copied
    }

    /// Przenosi stary wygaszacz „MacGlow.saver” do Kosza (nowy instaluje się jako „Lumen.saver”).
    @discardableResult
    static func removeOldSaver(in directory: URL) -> Bool {
        let old = directory.appending(path: oldSaverName)
        guard FileManager.default.fileExists(atPath: old.path) else { return false }
        return (try? FileManager.default.trashItem(at: old, resultingItemURL: nil)) != nil
    }

    static func runAll() {
        migrateDefaults(from: UserDefaults(suiteName: oldBundleID), to: .standard)
    }
}
