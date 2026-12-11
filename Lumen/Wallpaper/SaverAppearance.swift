import ScreenSaver
import SwiftUI

struct SaverAppearance: Equatable {
    var style: WallpaperStyle = .aurora
    var palette: GlowPalette = .violet
    var showClock = false

    private static let module = "com.local.lumen.saver"

    static func load() -> Self {
        guard let defaults = ScreenSaverDefaults(forModuleWithName: module) else { return Self() }
        var result = Self()
        if let style = defaults.string(forKey: "style").flatMap(WallpaperStyle.init(rawValue:)),
           WallpaperStyle.builtIn.contains(style) {
            result.style = style
        }
        if let palette = defaults.string(forKey: "palette").flatMap(GlowPalette.init(rawValue:)),
           GlowPalette.presets.contains(palette) {
            result.palette = palette
        }
        result.showClock = defaults.bool(forKey: "showClock")
        return result
    }

    func save() {
        guard let defaults = ScreenSaverDefaults(forModuleWithName: Self.module) else { return }
        defaults.set(style.rawValue, forKey: "style")
        defaults.set(palette.rawValue, forKey: "palette")
        defaults.set(showClock, forKey: "showClock")
        defaults.synchronize()
    }

    func preview(frameRate: Int) -> some View {
        WallpaperView(style: style, palette: palette, speed: 1, density: 0.6,
                      frameRate: frameRate, isPaused: false)
            .overlay(alignment: .bottomTrailing) {
                if showClock { DesktopWidget(kind: .clock).padding(28) }
            }
    }
}

struct SaverAppearanceFields: View {
    @Binding var appearance: SaverAppearance
    var bundle: Bundle = .main

    var body: some View {
        Picker(String(localized: "Styl", bundle: bundle), selection: $appearance.style) {
            ForEach(WallpaperStyle.builtIn) { Text($0.title(in: bundle)).tag($0) }
        }
        Picker(String(localized: "Kolory", bundle: bundle), selection: $appearance.palette) {
            ForEach(GlowPalette.presets) { Text($0.title, bundle: bundle).tag($0) }
        }
        Toggle(String(localized: "Pokaż godzinę na wygaszaczu", bundle: bundle), isOn: $appearance.showClock)
    }
}
