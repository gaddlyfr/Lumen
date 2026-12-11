import SwiftUI
import UniformTypeIdentifiers

struct WallpaperExportView: View {
    @Environment(AppController.self) private var controller
    @State private var selectedDisplay: String?
    @State private var width = 3840
    @State private var exporting = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionTitle(title: "Eksport tapety", symbol: "square.and.arrow.up")
            HStack {
                Picker("Monitor", selection: $selectedDisplay) {
                    Text("Główny").tag(nil as String?)
                    ForEach(NSScreen.screens, id: \.profileKey) { screen in
                        Text(screen.localizedName).tag(Optional(screen.profileKey))
                    }
                }
                Picker("Dłuższa krawędź", selection: $width) {
                    Text("1920 px").tag(1920)
                    Text("3840 px").tag(3840)
                    Text("6144 px").tag(6144)
                }
                Button("Zapisz PNG…") { export() }
                    .disabled(exporting)
            }
            if let error { Text(error).font(.caption) }
        }
        .card()
    }

    private func export() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "Lumen.png"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let now = Date()
        let screen = NSScreen.screens.first { $0.profileKey == selectedDisplay } ?? NSScreen.screens.first { $0.displayID == CGMainDisplayID() }
        var settings = controller.store.settings
        settings.automation.profile(for: screen?.profileKey, at: now)?.apply(to: &settings)
        let shader = settings.wallpaperStyle == .customShader ? controller.shaders.shader(id: settings.customShaderID)?.source : nil
        let ratio = screen.map { $0.frame.height / max(1, $0.frame.width) } ?? 9.0 / 16.0
        let length = CGFloat(width)
        let size = CGSize(width: max(1, (length / max(1, ratio)).rounded()),
                          height: max(1, (length * min(1, ratio)).rounded()))
        let playback = screen?.displayID.flatMap { controller.wallpaper.playback[$0] }
        let staticMedia = settings.desktop.staticOnBattery && controller.wallpaper.model.isOnBattery
        exporting = true
        error = nil
        Task {
            defer { exporting = false }
            do {
                try await WallpaperFrameExporter.export(settings: settings, shader: shader, date: now, size: size, to: url,
                                                        playback: playback, staticMedia: staticMedia)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
