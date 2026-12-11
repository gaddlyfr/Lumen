import SwiftUI

/// Tapeta w wybranym stylu. Czas liczony od uruchomienia aplikacji (precyzja float w shaderze).
struct WallpaperView: View {
    let style: WallpaperStyle
    let palette: GlowPalette
    let speed: Double
    let density: Double
    let frameRate: Int
    let isPaused: Bool
    /// Plik wideo/GIF dla stylu „Własne wideo”.
    var videoURL: URL?
    var freezeFirstFrame = false
    /// Pełne źródło Metal dla stylu „Własny shader”.
    var customShaderSource: String?

    var colors: WallpaperColors?
    var snapshot: Date?
    var playback: WallpaperPlayback?

    private var frameObserver: ((Float) -> Void)? {
        playback.map { playback in { [style] time in playback.record(style: style, time: time) } }
    }

    static let start = Date()
    private var resolvedColors: WallpaperColors { colors ?? WallpaperColors(palette) }

    var body: some View {
        Group {
            if style == .video {
                if let videoURL {
                    if freezeFirstFrame {
                        StaticMediaView(url: videoURL)
                    } else {
                        VideoWallpaperView(url: videoURL, isPaused: isPaused, playback: playback)
                    }
                } else {
                    placeholder(symbol: "film", text: String(localized: "Wybierz plik wideo lub GIF w ustawieniach"))
                }
            } else if style == .customShader {
                if let customShaderSource {
                    NebulaMetalView(fragment: UserShader.entryPoint, source: customShaderSource, palette: palette, speed: speed,
                                    density: density, frameRate: frameRate, isPaused: isPaused, colors: colors, onFrame: frameObserver)
                        .id(customShaderSource.hashValue)
                } else {
                    placeholder(symbol: "wand.and.stars", text: String(localized: "Wybierz shader w ustawieniach"))
                }
            } else if let fragment = style.shaderFragment {
                // Style z shaderem Metal mają własny zegar i pętlę renderowania (MTKView); .id — nowy renderer przy zmianie stylu.
                NebulaMetalView(fragment: fragment, palette: palette, speed: speed, density: density, frameRate: frameRate, isPaused: isPaused, colors: colors, onFrame: frameObserver)
                    .id(fragment)
            } else if let snapshot {
                canvas(time: snapshot.timeIntervalSince(Self.start) * speed, date: snapshot)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / Double(max(frameRate, 1)), paused: isPaused)) { timeline in
                    let time = timeline.date.timeIntervalSince(Self.start) * speed
                    canvas(time: time, date: timeline.date)
                }
            }
        }
        .background(Color.black)
        .ignoresSafeArea()
    }

    private func placeholder(symbol: String, text: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: symbol).font(.largeTitle)
            Text(text).font(.caption).multilineTextAlignment(.center)
        }
        .foregroundStyle(resolvedColors.primary.opacity(0.6))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LinearGradient(colors: [resolvedColors.secondary.opacity(0.25), .black], startPoint: .top, endPoint: .bottom))
    }

    @ViewBuilder
    private func canvas(time: Double, date: Date) -> some View {
        switch style {
        case .nebula, .aurora, .waves, .matrix, .blackHole, .lava, .pixelOcean, .galaxy, .synthwave, .video, .customShader:
            EmptyView()
        case .particleClock:
            ParticleClockCanvas(clock: CrystalFieldCache.clock(density: density), date: date, time: time, palette: resolvedColors)
        case .cave:
            CrystalCaveCanvas(cave: CrystalFieldCache.cave(density: density), time: time, palette: resolvedColors)
        case .crystals:
            CrystalFieldCanvas(field: CrystalFieldCache.field(density: density), time: time, palette: resolvedColors)
        case .constellation:
            ConstellationCanvas(constellation: CrystalFieldCache.constellation(density: density), time: time, palette: resolvedColors)
        }
    }
}

/// Generowanie pól jest tanie, ale nie ma sensu robić go co klatkę — pamiętamy ostatnie.
@MainActor
enum CrystalFieldCache {
    private static var fieldCache: (Double, CrystalField)?
    private static var constellationCache: (Double, Constellation)?
    private static var caveCache: (Double, CrystalCave)?
    private static var clockCache: (Double, ParticleClock)?

    static func clock(density: Double) -> ParticleClock {
        if let cached = clockCache, cached.0 == density { return cached.1 }
        let clock = ParticleClock(density: density)
        clockCache = (density, clock)
        return clock
    }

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
