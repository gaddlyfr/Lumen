import SwiftUI

/// Galeria stylów od społeczności: shadery z folderu `Gallery` w repozytorium Lumen na GitHubie.
struct GalleryView: View {
    @Environment(AppController.self) private var controller
    @Environment(\.openWindow) private var openWindow
    @State private var entries: [GalleryEntry] = []
    @State private var previews: [String: String] = [:] // id → skompilowane źródło
    @State private var isLoading = false
    @State private var message: String?
    @State private var installing: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            HStack {
                SectionTitle(title: "Galeria stylów", symbol: "square.grid.2x2")
                Spacer()
                Button {
                    Task { await load() }
                } label: {
                    Label("Odśwież", systemImage: "arrow.clockwise")
                }
                .disabled(isLoading)
            }
            Text("Shadery od innych użytkowników. Chcesz dodać swój? Wyślij plik .metal jako pull request do folderu Gallery w repozytorium gaddlyfr/Lumen.")
                .font(.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
            if let message {
                Text(message).font(.callout).foregroundStyle(Theme.Colors.textSecondary)
            }
            if isLoading && entries.isEmpty {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 240), spacing: Theme.Spacing.l)], spacing: Theme.Spacing.l) {
                        ForEach(entries) { entry in
                            card(entry)
                        }
                    }
                }
            }
        }
        .padding(Theme.Spacing.xl)
        .frame(minWidth: 820, minHeight: 560)
        .background(Theme.Colors.background)
        .task { await load() }
    }

    private func card(_ entry: GalleryEntry) -> some View {
        let installed = controller.shaders.shader(id: "gallery-" + entry.id) != nil
        return VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Group {
                if let source = previews[entry.id] {
                    NebulaMetalView(fragment: UserShader.entryPoint, source: source, palette: controller.store.settings.wallpaperPalette,
                                    speed: 1, density: 0.5, frameRate: 15, isPaused: false)
                } else {
                    Color.black.overlay(ProgressView().controlSize(.small))
                }
            }
            .frame(height: 130)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            Text(entry.name).font(.headline).foregroundStyle(Theme.Colors.textPrimary)
            Text(String(localized: "autor: \(entry.author)")).font(.caption).foregroundStyle(Theme.Colors.textSecondary)
            if let description = entry.description {
                Text(description).font(.caption).foregroundStyle(Theme.Colors.textSecondary).lineLimit(2)
            }
            HStack {
                if installing == entry.id {
                    ProgressView().controlSize(.small)
                } else if installed {
                    Button("Ustaw jako tapetę") { setWallpaper(entry) }
                        .buttonStyle(.borderedProminent)
                    Button("Edytuj") {
                        controller.store.settings.customShaderID = "gallery-" + entry.id
                        openWindow(id: LumenApp.shaderEditorID)
                    }
                } else {
                    Button("Zainstaluj") { Task { await install(entry, setAsWallpaper: false) } }
                    Button("Zainstaluj i ustaw") { Task { await install(entry, setAsWallpaper: true) } }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .card()
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            entries = try await ShaderLibrary.fetchGallery()
            message = entries.isEmpty ? String(localized: "Galeria jest na razie pusta.") : nil
            for entry in entries where previews[entry.id] == nil {
                if let code = try? await ShaderLibrary.fetchCode(entry) {
                    let source = NebulaShader.customSource(code)
                    let ok = await Task.detached { NebulaRenderer.compileError(source: source, fragment: UserShader.entryPoint) == nil }.value
                    if ok { previews[entry.id] = source }
                }
            }
        } catch {
            message = String(localized: "Nie udało się pobrać galerii. Sprawdź połączenie z internetem.")
        }
    }

    private func install(_ entry: GalleryEntry, setAsWallpaper: Bool) async {
        installing = entry.id
        defer { installing = nil }
        if let error = await controller.shaders.install(entry) {
            message = error
            return
        }
        message = String(localized: "Zainstalowano: \(entry.name)")
        if setAsWallpaper { setWallpaper(entry) } else { controller.shadersChanged() }
    }

    private func setWallpaper(_ entry: GalleryEntry) {
        controller.store.settings.customShaderID = "gallery-" + entry.id
        controller.store.settings.wallpaperStyle = .customShader
        controller.store.settings.wallpaperEnabled = true
        controller.shadersChanged()
    }
}
