import SwiftUI

struct SettingsView: View {
    @Environment(AppController.self) private var controller
    @State private var confirmReset = false

    var body: some View {
        @Bindable var store = controller.store
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                HStack(spacing: Theme.Spacing.s) {
                    Image(systemName: "sparkles")
                        .font(.largeTitle.weight(.semibold))
                        .foregroundStyle(Theme.accentGradient)
                    VStack(alignment: .leading) {
                        Text("MacGlow")
                            .font(.largeTitle.weight(.bold))
                            .foregroundStyle(Theme.Colors.textPrimary)
                        Text("Podświetlenie aktywnego okna i żywa tapeta")
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                }

                highlightSection(store: store)
                wallpaperSection(store: store)
                generalSection(store: store)
            }
            .padding(Theme.Spacing.xl)
        }
        .frame(width: 560, height: 720)
        .background(Theme.Colors.background)
        .tint(Theme.Colors.accent)
        .alert("Przywrócić ustawienia domyślne?", isPresented: $confirmReset) {
            Button("Przywróć", role: .destructive) { store.reset() }
            Button("Anuluj", role: .cancel) {}
        }
    }

    private func highlightSection(store: SettingsStore) -> some View {
        @Bindable var store = store
        return VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack {
                SectionTitle(title: "Podświetlenie aktywnego okna", symbol: "macwindow")
                Spacer()
                Toggle("", isOn: $store.settings.highlightEnabled).toggleStyle(.switch).labelsHidden()
                    .accessibilityLabel(Text("Podświetlenie aktywnego okna"))
            }
            Group {
                PalettePicker(selection: $store.settings.highlightPalette)
                LabeledSlider(title: "Grubość ramki", value: $store.settings.borderWidth, range: 1...8) { String(format: "%.1f pt", $0) }
                LabeledSlider(title: "Zaokrąglenie rogów", value: $store.settings.cornerRadius, range: 0...30) { String(format: "%.0f pt", $0) }
                LabeledSlider(title: "Poświata", value: $store.settings.glowRadius, range: 0...40) { String(format: "%.0f", $0) }
                Toggle("Płynnie przesuwaj ramkę przy zmianie okna", isOn: $store.settings.animateFocusChange)
                Toggle("Przyciemnij pozostałe okna", isOn: $store.settings.dimOthers)
                if store.settings.dimOthers {
                    LabeledSlider(title: "Intensywność przyciemnienia", value: $store.settings.dimOpacity, range: 0.1...0.8) {
                        "\(Int($0 * 100))%"
                    }
                }
            }
            .disabled(!store.settings.highlightEnabled)
            .opacity(store.settings.highlightEnabled ? 1 : 0.45)
            Text("Ramka nie wymaga żadnych uprawnień. Nie jest rysowana wokół okien w trybie pełnoekranowym.")
                .font(.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .card()
    }

    private func wallpaperSection(store: SettingsStore) -> some View {
        @Bindable var store = store
        let settings = store.settings
        return VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack {
                SectionTitle(title: "Żywa tapeta", symbol: "sparkles.rectangle.stack")
                Spacer()
                Toggle("", isOn: $store.settings.wallpaperEnabled).toggleStyle(.switch).labelsHidden()
                    .accessibilityLabel(Text("Żywa tapeta"))
            }
            Group {
                HStack(spacing: Theme.Spacing.s) {
                    ForEach(WallpaperStyle.allCases) { style in
                        Button {
                            withAnimation(Theme.spring) { store.settings.wallpaperStyle = style }
                        } label: {
                            VStack(spacing: 6) {
                                WallpaperView(
                                    style: style,
                                    palette: settings.wallpaperPalette,
                                    speed: settings.speed,
                                    density: settings.density,
                                    frameRate: 15,
                                    isPaused: !settings.wallpaperEnabled
                                )
                                .frame(height: 90)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .strokeBorder(settings.wallpaperStyle == style ? AnyShapeStyle(settings.wallpaperPalette.gradient) : AnyShapeStyle(Theme.Colors.border),
                                                      lineWidth: settings.wallpaperStyle == style ? 2 : 1)
                                )
                                Text(style.title)
                                    .font(.callout.weight(settings.wallpaperStyle == style ? .semibold : .regular))
                                    .foregroundStyle(settings.wallpaperStyle == style ? Theme.Colors.textPrimary : Theme.Colors.textSecondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(style.title))
                        .accessibilityAddTraits(settings.wallpaperStyle == style ? .isSelected : [])
                    }
                }
                PalettePicker(selection: $store.settings.wallpaperPalette)
                LabeledSlider(title: "Prędkość", value: $store.settings.speed, range: 0.2...3) { String(format: "%.1f×", $0) }
                LabeledSlider(title: "Gęstość", value: $store.settings.density, range: 0...1) { "\(Int($0 * 100))%" }
                Picker("Liczba klatek", selection: $store.settings.frameRate) {
                    ForEach(GlowSettings.frameRates, id: \.self) { Text("\($0) kl./s").tag($0) }
                }
                .pickerStyle(.segmented)
                Toggle("Wstrzymuj, gdy Mac pracuje na baterii", isOn: $store.settings.pauseOnBattery)
            }
            .disabled(!settings.wallpaperEnabled)
            .opacity(settings.wallpaperEnabled ? 1 : 0.45)
            Text("Tapeta zatrzymuje się sama, gdy pulpit jest zasłonięty (np. aplikacją na pełnym ekranie), gdy ekran śpi i w trybie niskiego zużycia energii. Mgławica liczona jest na GPU.")
                .font(.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .card()
    }

    private func generalSection(store: SettingsStore) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionTitle(title: "Ogólne", symbol: "gearshape")
            Toggle("Uruchamiaj MacGlow po zalogowaniu", isOn: Binding(
                get: { controller.launchAtLogin },
                set: { controller.setLaunchAtLogin($0) }
            ))
            if let error = controller.errorMessage {
                Text(error).font(.caption).foregroundStyle(.red)
            }
            HStack {
                Text("MacGlow działa w pasku menu (ikona ✦). Bez telemetrii i bez internetu.")
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                Spacer()
                Button("Przywróć domyślne") { confirmReset = true }
            }
        }
        .card()
    }
}
