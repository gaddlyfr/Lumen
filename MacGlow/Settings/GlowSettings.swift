import Foundation

enum WallpaperStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case nebula, aurora, waves, crystals, cave, constellation

    var id: String { rawValue }

    var title: String {
        switch self {
        case .nebula: String(localized: "Mgławica")
        case .aurora: String(localized: "Zorza")
        case .waves: String(localized: "Fale")
        case .crystals: String(localized: "Kryształy")
        case .cave: String(localized: "Kryształowa jaskinia")
        case .constellation: String(localized: "Konstelacja")
        }
    }

    var symbol: String {
        switch self {
        case .nebula: "cloud.fill"
        case .aurora: "sparkles"
        case .waves: "water.waves"
        case .crystals: "diamond.fill"
        case .cave: "mountain.2.fill"
        case .constellation: "point.3.connected.trianglepath.dotted"
        }
    }

    /// Nazwa funkcji shadera Metal dla stylów renderowanych na GPU (nil = Canvas).
    var shaderFragment: String? {
        switch self {
        case .nebula: "nebulaFragment"
        case .aurora: "auroraFragment"
        case .waves: "wavesFragment"
        case .crystals, .cave, .constellation: nil
        }
    }
}

/// Ustawienia tapety MacGlow (zapisywane w UserDefaults jako JSON). Nieznane klucze ze starszych wersji są pomijane.
struct GlowSettings: Codable, Equatable, Sendable {
    // Żywa tapeta
    var wallpaperEnabled = true
    var wallpaperStyle: WallpaperStyle = .nebula
    var wallpaperPalette: GlowPalette = .violet
    var speed: Double = 1
    var density: Double = 0.5
    var frameRate: Int = 30
    /// Tryb niskiego zużycia energii wstrzymuje tapetę zawsze; to ustawienie dodatkowo wstrzymuje ją na baterii.
    var pauseOnBattery = false

    static let frameRates = [15, 30, 60]

    init() {}

    // Brakujące klucze (np. po aktualizacji) dostają wartości domyślne.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = GlowSettings()
        wallpaperEnabled = try c.decodeIfPresent(Bool.self, forKey: .wallpaperEnabled) ?? d.wallpaperEnabled
        wallpaperStyle = (try? c.decodeIfPresent(WallpaperStyle.self, forKey: .wallpaperStyle)) ?? d.wallpaperStyle
        wallpaperPalette = (try? c.decodeIfPresent(GlowPalette.self, forKey: .wallpaperPalette)) ?? d.wallpaperPalette
        speed = try c.decodeIfPresent(Double.self, forKey: .speed) ?? d.speed
        density = try c.decodeIfPresent(Double.self, forKey: .density) ?? d.density
        frameRate = try c.decodeIfPresent(Int.self, forKey: .frameRate) ?? d.frameRate
        pauseOnBattery = try c.decodeIfPresent(Bool.self, forKey: .pauseOnBattery) ?? d.pauseOnBattery
    }
}
