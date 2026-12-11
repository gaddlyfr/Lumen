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
            .overlay(alignment: .bottomTrailing) { DesktopWidgets(clock: showClock) }
    }
}

struct SaverAppearanceFields: View {
    @Binding var appearance: SaverAppearance

    var body: some View {
        Picker("Styl", selection: $appearance.style) {
            ForEach(WallpaperStyle.builtIn) { Text($0.title).tag($0) }
        }
        Picker("Kolory", selection: $appearance.palette) {
            ForEach(GlowPalette.presets) { Text($0.title).tag($0) }
        }
        Toggle("Pokaż godzinę na wygaszaczu", isOn: $appearance.showClock)
    }
}
