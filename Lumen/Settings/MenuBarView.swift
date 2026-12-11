import SwiftUI

/// Okienko z paska menu: szybkie przełączniki.
struct MenuBarView: View {
    @Environment(AppController.self) private var controller
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        @Bindable var store = controller.store
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: "sparkles")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Theme.accentGradient)
                Text("Lumen")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer()
            }

            UpdateBanner(checker: controller.updates)

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Toggle(isOn: $store.settings.wallpaperEnabled) {
                    Label("Żywa tapeta", systemImage: "sparkles.rectangle.stack")
                }
                .toggleStyle(.switch)
                if store.settings.wallpaperEnabled {
                    StylePicker(selection: $store.settings.wallpaperStyle,
                                hasVideo: store.settings.availableVideoURL != nil,
                                hasShader: controller.shaders.shader(id: store.settings.customShaderID) != nil)
                    PalettePicker(selection: $store.settings.wallpaperPalette)
                    if (store.settings.desktop.pauseUntil ?? .distantPast) > Date() {
                        Button("Wznów animację") { store.settings.desktop.pauseUntil = nil }
                    } else {
                        Button("Wstrzymaj na 30 min") {
                            store.settings.desktop.pauseUntil = Date().addingTimeInterval(30 * 60)
                        }
                    }
                    if controller.wallpaper.model.globallyPaused {
                        Label("Animacja wstrzymana", systemImage: "pause.circle")
                            .font(.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                }
            }
            .card()

            HStack {
                Button {
                    openSettings()
                    NSApp.activate(ignoringOtherApps: true)
                } label: {
                    Label("Ustawienia…", systemImage: "gearshape")
                }
                .keyboardShortcut(",")
                Spacer()
                Button("Zakończ") {
                    controller.shutdown()
                    NSApp.terminate(nil)
                }
                .keyboardShortcut("q")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(Theme.Colors.textSecondary)
        }
        .tint(Theme.Colors.accent)
        .foregroundStyle(Theme.Colors.textPrimary)
        .padding(Theme.Spacing.l)
        .frame(width: 320)
        .background(Theme.Colors.background)
        .animation(Theme.spring, value: store.settings)
    }
}
