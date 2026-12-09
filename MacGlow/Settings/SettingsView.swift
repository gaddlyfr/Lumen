import SwiftUI

struct SettingsView: View {
    @Environment(AppController.self) private var controller
    @State private var confirmReset = false
    @State private var saverMessage: String?
    @State private var saverRefresh = false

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
                        Text("Żywa tapeta dla Twojego Maca")
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                }

                wallpaperSection(store: store)
                saverSection
                generalSection(store: store)
            }
            .padding(Theme.Spacing.xl)
        }
        .frame(width: 560, height: 760)
        .background(Theme.Colors.background)
        .tint(Theme.Colors.accent)
        .alert("Przywrócić ustawienia domyślne?", isPresented: $confirmReset) {
            Button("Przywróć", role: .destructive) { store.reset() }
            Button("Anuluj", role: .cancel) {}
        }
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
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Theme.Spacing.s), count: 3), spacing: Theme.Spacing.m) {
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

    private var saverSection: some View {
        let installer = ScreenSaverInstaller()
        return VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionTitle(title: "Wygaszacz ekranu", symbol: "sparkles.tv")
            Text("Te same style jako wygaszacz ekranu — widoczny też na ekranie blokady. Styl i kolory wybierzesz w Ustawieniach systemowych → Wygaszacz ekranu → MacGlow → Opcje.")
                .font(.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                if installer.isInstalled && !installer.needsUpdate {
                    Label("Zainstalowany", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else if installer.needsUpdate {
                    Label("Dostępna nowa wersja wygaszacza", systemImage: "arrow.down.circle")
                        .foregroundStyle(Theme.Colors.accentLight)
                }
                Spacer()
                Button(installer.isInstalled ? (installer.needsUpdate ? "Zaktualizuj" : "Zainstaluj ponownie") : "Zainstaluj wygaszacz") {
                    do {
                        try installer.install()
                        saverMessage = String(localized: "Gotowe — wybierz MacGlow w ustawieniach wygaszacza.")
                        ScreenSaverInstaller.openSettings()
                    } catch {
                        saverMessage = error.localizedDescription
                    }
                    saverRefresh.toggle()
                }
                if installer.isInstalled {
                    Button("Usuń") {
                        try? installer.uninstall()
                        saverMessage = nil
                        saverRefresh.toggle()
                    }
                }
            }
            .id(saverRefresh)
            if let saverMessage {
                Text(saverMessage).font(.caption).foregroundStyle(Theme.Colors.textSecondary)
            }
        }
        .card()
    }

    private func generalSection(store: SettingsStore) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionTitle(title: "Ogólne", symbol: "gearshape")
            UpdateSettingsSection(checker: controller.updates)
            Divider().overlay(Theme.Colors.border)
            Toggle("Uruchamiaj MacGlow po zalogowaniu", isOn: Binding(
                get: { controller.launchAtLogin },
                set: { controller.setLaunchAtLogin($0) }
            ))
            if let error = controller.errorMessage {
                Text(error).font(.caption).foregroundStyle(.red)
            }
            HStack {
                Text("MacGlow działa w pasku menu (ikona ✦). Bez telemetrii; z internetem łączy się tylko, żeby sprawdzić aktualizacje (można wyłączyć).")
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                Spacer()
                Button("Przywróć domyślne") { confirmReset = true }
            }
        }
        .card()
    }
}
