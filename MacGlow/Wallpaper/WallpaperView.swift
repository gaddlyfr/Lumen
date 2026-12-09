import SwiftUI

/// Tapeta w wybranym stylu. Czas liczony od uruchomienia aplikacji (precyzja float w shaderze).
struct WallpaperView: View {
    let style: WallpaperStyle
    let palette: GlowPalette
    let speed: Double
    let density: Double
    let frameRate: Int
    let isPaused: Bool

    private static let start = Date()

    var body: some View {
        Group {
            if let fragment = style.shaderFragment {
                // Style z shaderem Metal mają własny zegar i pętlę renderowania (MTKView); .id — nowy renderer przy zmianie stylu.
                NebulaMetalView(fragment: fragment, palette: palette, speed: speed, density: density, frameRate: frameRate, isPaused: isPaused)
                    .id(fragment)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / Double(max(frameRate, 1)), paused: isPaused)) { timeline in
                    let time = timeline.date.timeIntervalSince(Self.start) * speed
                    canvas(time: time)
                }
            }
        }
        .background(Color.black)
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func canvas(time: Double) -> some View {
        switch style {
        case .nebula, .aurora, .waves:
            EmptyView()
        case .cave:
            CrystalCaveCanvas(cave: CrystalFieldCache.cave(density: density), time: time, palette: palette)
        case .crystals:
            CrystalFieldCanvas(field: CrystalFieldCache.field(density: density), time: time, palette: palette)
        case .constellation:
            ConstellationCanvas(constellation: CrystalFieldCache.constellation(density: density), time: time, palette: palette)
        }
    }
}

/// Generowanie pól jest tanie, ale nie ma sensu robić go co klatkę — pamiętamy ostatnie.
@MainActor
enum CrystalFieldCache {
    private static var fieldCache: (Double, CrystalField)?
    private static var constellationCache: (Double, Constellation)?
    private static var caveCache: (Double, CrystalCave)?

    static func cave(density: Double) -> CrystalCave {
        if let cached = caveCache, cached.0 == density { return cached.1 }
        let cave = CrystalCave(density: density)
        caveCache = (density, cave)
        return cave
    }

    static func field(density: Double) -> CrystalField {
        if let cached = fieldCache, cached.0 == density { return cached.1 }
        let field = CrystalField(density: density)
        fieldCache = (density, field)
        return field
    }

    static func constellation(density: Double) -> Constellation {
        if let cached = constellationCache, cached.0 == density { return cached.1 }
        let constellation = Constellation(density: density)
        constellationCache = (density, constellation)
        return constellation
    }
}
