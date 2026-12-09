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
                Text("MacGlow")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer()
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Toggle(isOn: $store.settings.highlightEnabled) {
                    Label("Podświetlenie okna", systemImage: "macwindow")
                }
                .toggleStyle(.switch)
                if store.settings.highlightEnabled {
                    PalettePicker(selection: $store.settings.highlightPalette)
                    Toggle("Przyciemnij pozostałe okna", isOn: $store.settings.dimOthers)
                        .toggleStyle(.checkbox)
                        .font(.callout)
                }
            }
            .card()

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Toggle(isOn: $store.settings.wallpaperEnabled) {
                    Label("Żywa tapeta", systemImage: "sparkles.rectangle.stack")
                }
                .toggleStyle(.switch)
                if store.settings.wallpaperEnabled {
                    StylePicker(selection: $store.settings.wallpaperStyle)
                    PalettePicker(selection: $store.settings.wallpaperPalette)
                    if controller.wallpaper.model.globallyPaused {
                        Label("Wstrzymana — bateria, tryb niskiego zużycia energii lub uśpiony ekran", systemImage: "pause.circle")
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
