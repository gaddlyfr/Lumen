import SwiftUI
import GaddlyUI

/// Strony okna ustawień (pasek boczny).
enum SettingsPage: String, CaseIterable, Identifiable {
    case wallpaper, colors, automation, desktop, custom, export, saver, general

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .wallpaper: "Żywa tapeta"
        case .colors: "Kolory"
        case .automation: "Monitory i automatyzacja"
        case .desktop: "Interakcje i widżety"
        case .custom: "Własne tapety"
        case .export: "Eksport tapety"
        case .saver: "Wygaszacz ekranu"
        case .general: "Ogólne"
        }
    }

    var symbol: String {
        switch self {
        case .wallpaper: "sparkles.rectangle.stack"
        case .colors: "paintpalette"
        case .automation: "display.2"
        case .desktop: "cursorarrow.rays"
        case .custom: "wand.and.stars"
        case .export: "square.and.arrow.up"
        case .saver: "sparkles.tv"
        case .general: "gearshape"
        }
    }
}

struct SettingsView: View {
    @Environment(AppController.self) private var controller
    @State private var confirmReset = false
    @State private var saverMessage: String?
    @State private var saverRefresh = false
    @State private var showSaverPreview = false

    @State private var page: SettingsPage = .wallpaper

    var body: some View {
        @Bindable var store = controller.store
        HStack(spacing: 0) {
            sidebar
            Rectangle().fill(Kit.hairline).frame(width: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    UpdateBanner(checker: controller.updates)
                    content(store: store)
                }
                .padding(Theme.Spacing.xl)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(page)
        }
        .frame(width: 860, height: 660)
        .background(AuroraBackground(radius: 520))
        .tint(Theme.Colors.accent)
        .toggleStyle(.switchRow)
        .buttonStyle(.subtle)
        .alert("Przywrócić ustawienia domyślne?", isPresented: $confirmReset) {
            Button("Przywróć", role: .destructive) { store.reset() }
            Button("Anuluj", role: .cancel) {}
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            AppHeader("Lumen", size: .compact)
                .padding(.horizontal, Theme.Spacing.s)
                .padding(.top, Theme.Spacing.l)
                .padding(.bottom, Theme.Spacing.l)
            ForEach(SettingsPage.allCases) { item in
                let selected = item == page
                Button {
                    withAnimation(Theme.spring) { page = item }
                } label: {
                    HStack(spacing: 10) {
                        IconTile(symbol: item.symbol, size: 24, isActive: selected)
                        Text(item.title)
                            .font(.callout.weight(selected ? .semibold : .regular))
                            .foregroundStyle(selected ? Theme.Colors.textPrimary : Theme.Colors.textSecondary)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(selected ? Color.white.opacity(0.07) : .clear))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            Spacer()
        }
        .padding(.horizontal, Theme.Spacing.m)
        .frame(width: 230)
        .background(Color.black.opacity(0.35))
    }

    @ViewBuilder
    private func content(store: SettingsStore) -> some View {
        switch page {
        case .wallpaper: wallpaperSection(store: store)
        case .colors: ColorsSection(store: store)
        case .automation: AutomationSettingsView()
        case .desktop: DesktopSettingsView()
        case .custom: CustomContentSection()
        case .export: WallpaperExportView()
        case .saver: saverSection
        case .general: generalSection(store: store)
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
                    ForEach(WallpaperStyle.builtIn) { style in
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
                                    isPaused: !settings.wallpaperEnabled || settings.wallpaperStyle != style || controller.wallpaper.model.globallyPaused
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
            Text("Te same style jako wygaszacz ekranu — widoczny też na ekranie blokady. Styl i kolory wybierzesz w Ustawieniach systemowych → Wygaszacz ekranu → Lumen → Opcje.")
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
                        saverMessage = String(localized: "Gotowe — wybierz Lumen w ustawieniach wygaszacza.")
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
            Button("Podgląd i opcje wygaszacza…") { showSaverPreview = true }
                .sheet(isPresented: $showSaverPreview) { SaverPreviewView() }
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
            Hairline()
            Toggle("Uruchamiaj Lumen po zalogowaniu", isOn: Binding(
                get: { controller.launchAtLogin },
                set: { controller.setLaunchAtLogin($0) }
            ))
            if let error = controller.errorMessage {
                Text(error).font(.caption).foregroundStyle(.red)
            }
            HStack {
                Text("Lumen działa w pasku menu (ikona ✦). Bez telemetrii; z internetem łączy się tylko, żeby sprawdzić aktualizacje (można wyłączyć).")
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                Spacer()
                Button("Przywróć domyślne") { confirmReset = true }
            }
        }
        .card()
    }
}

/// L4 — paleta i własne kolory (edytor, zapisane palety, kod do udostępniania).
struct ColorsSection: View {
    @Bindable var store: SettingsStore
    @State private var codeInput = ""
    @State private var codeMessage: String?
    @State private var paletteName = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionTitle(title: "Kolory", symbol: "paintpalette")
            HStack {
                ColorPicker("Akcent interfejsu", selection: Binding(
                    get: { Theme.Colors.accent },
                    set: { if let rgb = AppAccent.rgb($0) { applyAccent(.custom(rgb)) } }
                ), supportsOpacity: false)
                Button("Domyślny") { applyAccent(.violet) }
                    .disabled(Theme.Colors.palette == .violet)
                Spacer()
                ColorPicker("Jeden kolor tapety", selection: Binding(
                    get: { store.settings.wallpaperPalette == .custom
                        ? Color(hex: store.settings.customPrimary) : store.settings.wallpaperPalette.primary },
                    set: { color in
                        guard let rgb = AppAccent.rgb(color) else { return }
                        var next = store.settings
                        next.customPrimary = rgb
                        next.customSecondary = rgb
                        next.wallpaperPalette = .custom
                        store.settings = next
                    }
                ), supportsOpacity: false)
            }
            Hairline()
            PalettePicker(selection: $store.settings.wallpaperPalette)
            if store.settings.wallpaperPalette == .custom {
                HStack(spacing: Theme.Spacing.l) {
                    ColorPicker("Jasny", selection: colorBinding(\.customPrimary), supportsOpacity: false)
                    ColorPicker("Ciemny", selection: colorBinding(\.customSecondary), supportsOpacity: false)
                    Spacer()
                    Text(CustomPalette.code(primary: store.settings.customPrimary, secondary: store.settings.customSecondary))
                        .font(.caption.monospaced())
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .textSelection(.enabled)
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(CustomPalette.code(primary: store.settings.customPrimary,
                                                                          secondary: store.settings.customSecondary), forType: .string)
                        codeMessage = String(localized: "Skopiowano kod palety")
                    } label: { Image(systemName: "doc.on.doc") }
                        .help(Text("Kopiuj kod"))
                }
                HStack {
                    TextField("Nazwa palety", text: $paletteName).textFieldStyle(.roundedBorder)
                    Button("Zapisz paletę") {
                        let name = paletteName.isEmpty ? String(localized: "Moja paleta") : paletteName
                        store.settings.savedPalettes.append(CustomPalette(name: name, primary: store.settings.customPrimary,
                                                                          secondary: store.settings.customSecondary))
                        paletteName = ""
                    }
                }
            }
            if !store.settings.savedPalettes.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: Theme.Spacing.s) {
                        ForEach(store.settings.savedPalettes) { palette in
                            Button {
                                store.settings.customPrimary = palette.primary
                                store.settings.customSecondary = palette.secondary
                                store.settings.wallpaperPalette = .custom
                            } label: {
                                HStack(spacing: 6) {
                                    Circle().fill(LinearGradient(colors: [Color(hex: palette.primary), Color(hex: palette.secondary)],
                                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 16, height: 16)
                                    Text(palette.name).font(.caption)
                                }
                                .padding(.horizontal, 8).padding(.vertical, 4)
                                .background(Capsule().fill(Theme.Colors.elevated))
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button("Kopiuj kod") {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(palette.shareCode, forType: .string)
                                }
                                Button("Usuń", role: .destructive) { store.settings.savedPalettes.removeAll { $0.id == palette.id } }
                            }
                        }
                    }
                }
            }
            HStack {
                TextField("Wklej kod palety, np. LUMEN-B79CFF-6A3CF0", text: $codeInput).textFieldStyle(.roundedBorder)
                Button("Użyj") {
                    if let colors = CustomPalette.parse(codeInput) {
                        store.settings.customPrimary = colors.primary
                        store.settings.customSecondary = colors.secondary
                        store.settings.wallpaperPalette = .custom
                        codeMessage = String(localized: "Ustawiono paletę z kodu")
                        codeInput = ""
                    } else {
                        codeMessage = String(localized: "Nieprawidłowy kod palety")
                    }
                }
                .disabled(codeInput.isEmpty)
            }
            if let codeMessage {
                Text(codeMessage).font(.caption).foregroundStyle(Theme.Colors.textSecondary)
            }
        }
        .card()
    }

    private func applyAccent(_ accent: AppAccent) {
        do {
            try AccentStore.shared.set(accent, for: "com.local.lumen")
            codeMessage = nil
        } catch {
            codeMessage = String(localized: "Nie udało się zapisać koloru.")
        }
    }

    private func colorBinding(_ keyPath: WritableKeyPath<GlowSettings, UInt32>) -> Binding<Color> {
        Binding(
            get: { Color(hex: store.settings[keyPath: keyPath]) },
            set: { store.settings[keyPath: keyPath] = $0.hexValue }
        )
    }
}

/// L8 + L11 + L12 — własne wideo/GIF, własne shadery, edytor i galeria.
struct CustomContentSection: View {
    @Environment(AppController.self) private var controller
    @Environment(\.openWindow) private var openWindow
    @State private var checkingVideo = false
    @State private var videoError: String?
    @State private var mediaFiles: [URL] = []

    var body: some View {
        @Bindable var store = controller.store
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionTitle(title: "Własne tapety", symbol: "wand.and.stars")

            HStack {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Wideo lub GIF").foregroundStyle(Theme.Colors.textPrimary)
                        Text(store.settings.videoPath.map { ($0 as NSString).lastPathComponent } ?? String(localized: "Nie wybrano pliku"))
                            .font(.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                } icon: {
                    Image(systemName: "film").foregroundStyle(Theme.accentGradient)
                }
                Spacer()
                if store.settings.availableVideoURL != nil {
                    Button(store.settings.wallpaperStyle == .video ? "Ustawione" : "Ustaw") {
                        store.settings.wallpaperStyle = .video
                        store.settings.wallpaperEnabled = true
                    }
                    .disabled(store.settings.wallpaperStyle == .video)
                }
                Button("Dodaj do biblioteki…") { pickVideo() }
                    .disabled(checkingVideo)
            }
            if !mediaFiles.isEmpty {
                Menu("Wybierz z biblioteki") {
                    ForEach(mediaFiles, id: \.self) { url in
                        Button(url.lastPathComponent) { selectVideo(url) }
                    }
                }
                .disabled(checkingVideo)
            }
            if store.settings.videoPath != nil && store.settings.availableVideoURL == nil {
                Label("Plik tapety jest niedostępny. Wybierz go ponownie.", systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            Text("Wideo gra w pętli bez dźwięku i wypełnia ekran. Zatrzymuje się razem z tapetą (zasłonięty pulpit, bateria).")
                .font(.caption)
                .foregroundStyle(Theme.Colors.textSecondary)

            Hairline()

            HStack {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Własny shader").foregroundStyle(Theme.Colors.textPrimary)
                        Text(controller.shaders.shader(id: store.settings.customShaderID)?.name ?? String(localized: "Nie wybrano"))
                            .font(.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                } icon: {
                    Image(systemName: "chevron.left.forwardslash.chevron.right").foregroundStyle(Theme.accentGradient)
                }
                Spacer()
                if !controller.shaders.shaders.isEmpty {
                    Picker("Shader", selection: Binding(
                        get: { store.settings.customShaderID ?? "" },
                        set: { id in
                            store.settings.customShaderID = id.isEmpty ? nil : id
                            if !id.isEmpty { store.settings.wallpaperStyle = .customShader; store.settings.wallpaperEnabled = true }
                        }
                    )) {
                        Text("—").tag("")
                        ForEach(controller.shaders.shaders) { Text($0.name).tag($0.id) }
                    }
                    .labelsHidden()
                    .frame(width: 160)
                }
            }
            HStack {
                Button {
                    openWindow(id: LumenApp.shaderEditorID)
                    NSApp.activate(ignoringOtherApps: true)
                } label: {
                    Label("Edytor shaderów", systemImage: "curlybraces")
                }
                Button {
                    openWindow(id: LumenApp.galleryID)
                    NSApp.activate(ignoringOtherApps: true)
                } label: {
                    Label("Galeria stylów", systemImage: "square.grid.2x2")
                }
                Spacer()
            }
            Text("Pisz shadery Metal z podglądem na żywo albo pobierz gotowe z galerii (łączy się z GitHubem tylko po jej otwarciu).")
                .font(.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .card()
        .onAppear { mediaFiles = WallpaperLibrary().files }
        .alert("Nie można odtworzyć pliku tapety", isPresented: Binding(
            get: { videoError != nil },
            set: { if !$0 { videoError = nil } }
        )) {
            Button("OK", role: .cancel) { videoError = nil }
        } message: {
            Text(videoError ?? "")
        }
    }

    private func pickVideo() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.movie, .gif]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        selectVideo(url)
    }

    private func selectVideo(_ url: URL) {
        checkingVideo = true
        Task {
            defer { checkingVideo = false }
            do {
                let library = WallpaperLibrary()
                let selected = try await library.importMedia(url)
                mediaFiles = library.files
                var settings = controller.store.settings
                settings.videoPath = selected.path
                settings.wallpaperStyle = .video
                settings.wallpaperEnabled = true
                settings.automation.mode = .off
                controller.store.settings = settings
            } catch {
                videoError = error.localizedDescription
            }
        }
    }
}
