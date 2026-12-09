import AppKit
import ServiceManagement
import SwiftUI

/// Spina ustawienia z podświetleniem i tapetą.
@Observable
@MainActor
final class AppController {
    let store: SettingsStore
    @ObservationIgnored let highlight: HighlightController
    @ObservationIgnored let wallpaper: WallpaperController
    var launchAtLogin = SMAppService.mainApp.status == .enabled
    var errorMessage: String?

    /// Uruchomienie jako host testów — nie pokazujemy nakładek.
    static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    init(store: SettingsStore? = nil) {
        self.store = store ?? SettingsStore()
        highlight = HighlightController()
        wallpaper = WallpaperController()
        self.store.onChange = { [weak self] settings in self?.apply(settings) }
        if !Self.isRunningTests {
            apply(self.store.settings)
        }
    }

    func apply(_ settings: GlowSettings) {
        highlight.apply(settings)
        wallpaper.apply(settings)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            errorMessage = error.localizedDescription
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func shutdown() {
        highlight.stop()
        wallpaper.stop()
    }
}
