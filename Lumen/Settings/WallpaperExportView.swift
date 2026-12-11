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
                Picker("Szerokość", selection: $width) {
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
        let screen = NSScreen.screens.first { $0.profileKey == selectedDisplay } ?? NSScreen.main
        var settings = controller.store.settings
        settings.automation.profile(for: screen?.profileKey, at: now)?.apply(to: &settings)
        let shader = settings.wallpaperStyle == .customShader ? controller.shaders.shader(id: settings.customShaderID)?.source : nil
        let ratio = screen.map { $0.frame.height / max(1, $0.frame.width) } ?? 9.0 / 16.0
        let size = CGSize(width: CGFloat(width), height: min(6144, max(1, (CGFloat(width) * ratio).rounded())))
        exporting = true
        error = nil
        Task {
            defer { exporting = false }
            do {
                try await WallpaperFrameExporter.export(settings: settings, shader: shader, date: now, size: size, to: url)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
