import AppKit
import ServiceManagement
import SwiftUI

/// Spina ustawienia z tapetą.
@Observable
@MainActor
final class AppController {
    static weak var active: AppController?
    let store: SettingsStore
    @ObservationIgnored let wallpaper: WallpaperController
    var launchAtLogin = SMAppService.mainApp.status == .enabled
    var errorMessage: String?
    let updates = UpdateChecker(repository: "Lumen")
    let shaders = ShaderLibrary()
    @ObservationIgnored let widgetPlacementEditor = WidgetPlacementEditor()

    /// Uruchomienie jako host testów — nie pokazujemy tapety.
    static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    init(store: SettingsStore? = nil) {
        if store == nil && !Self.isRunningTests { LegacyMigration.runAll() }
        self.store = store ?? SettingsStore()
        wallpaper = WallpaperController()
        self.store.onChange = { [weak self] settings in self?.apply(settings) }
        GlowPalette.customColors = (self.store.settings.customPrimary, self.store.settings.customSecondary)
        if !Self.isRunningTests {
            Self.active = self
            refreshFocus()
            apply(self.store.settings)
            // Po aktualizacji aplikacji wygaszacz (osobna kopia w ~/Library/Screen Savers) też dostaje nową wersję.
            let saver = ScreenSaverInstaller()
            if saver.isInstalled && saver.needsUpdate { try? saver.install() }
            updates.startAutomaticChecks()
        }
    }

    func refreshFocus() {
        Task { [weak self] in
            let focus = try? await LumenFocusFilter.current
            self?.wallpaper.setFocusPaused(focus?.paused ?? false)
        }
    }

    func apply(_ settings: GlowSettings) {
        GlowPalette.customColors = (settings.customPrimary, settings.customSecondary)
        wallpaper.model.customShaderSource = shaders.shader(id: settings.customShaderID)?.source
        wallpaper.apply(settings)
    }

    /// Po zapisaniu shadera w edytorze — odświeża tapetę, jeśli to ten wybrany.
    func shadersChanged() {
        apply(store.settings)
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
        wallpaper.stop()
    }
}
