import SwiftUI

/// Okienko z paska menu: szybkie przełączniki.
struct MenuBarView: View {
    @Environment(AppController.self) private var controller
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        @Bindable var store = controller.store
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            AppHeader("Lumen", size: .compact)

            UpdateBanner(checker: controller.updates)

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                PanelHeader("Żywa tapeta", symbol: "sparkles.rectangle.stack") {
                    Toggle(isOn: $store.settings.wallpaperEnabled) { Text("Żywa tapeta") }
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
                if store.settings.wallpaperEnabled {
                    StylePicker(selection: $store.settings.wallpaperStyle,
                                hasVideo: store.settings.availableVideoURL != nil,
                                hasShader: controller.shaders.shader(id: store.settings.customShaderID) != nil)
                    PalettePicker(selection: $store.settings.wallpaperPalette)
                    if (store.settings.desktop.pauseUntil ?? .distantPast) > Date() {
                        Button("Wznów animację") { store.settings.desktop.pauseUntil = nil }
                            .buttonStyle(.subtleWide)
                    } else {
                        Button("Wstrzymaj na 30 min") {
                            store.settings.desktop.pauseUntil = Date().addingTimeInterval(30 * 60)
                        }
                        .buttonStyle(.subtleWide)
                    }
                    if controller.wallpaper.model.globallyPaused {
                        Label("Animacja wstrzymana", systemImage: "pause.circle")
                            .font(.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                }
            }
            .card()

            HStack(spacing: 4) {
                Button {
                    openSettings()
                    NSApp.activate(ignoringOtherApps: true)
                } label: {
                    Label("Ustawienia…", systemImage: "gearshape")
                }
                .buttonStyle(.subtle)
                .keyboardShortcut(",")
                Spacer()
                Button {
                    controller.shutdown()
                    NSApp.terminate(nil)
                } label: { Image(systemName: "power") }
                    .buttonStyle(.circleIcon)
                    .help(Text("Zakończ"))
                    .accessibilityLabel(Text("Zakończ"))
                    .keyboardShortcut("q")
            }
        }
        .tint(Theme.Colors.accent)
        .foregroundStyle(Theme.Colors.textPrimary)
        .padding(Theme.Spacing.l)
        .frame(width: 320)
        .background(AuroraBackground(radius: 260))
        .animation(Theme.spring, value: store.settings)
    }
}
