import Foundation

enum WallpaperStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case nebula, crystals, constellation

    var id: String { rawValue }

    var title: String {
        switch self {
        case .nebula: String(localized: "Mgławica")
        case .crystals: String(localized: "Kryształy")
        case .constellation: String(localized: "Konstelacja")
        }
    }

    var symbol: String {
        switch self {
        case .nebula: "cloud.fill"
        case .crystals: "diamond.fill"
        case .constellation: "point.3.connected.trianglepath.dotted"
        }
    }
}

/// Wszystkie ustawienia MacGlow (zapisywane w UserDefaults jako JSON).
struct GlowSettings: Codable, Equatable, Sendable {
    // Podświetlenie aktywnego okna
    var highlightEnabled = true
    var borderWidth: Double = 3
    var cornerRadius: Double = 14
    var glowRadius: Double = 16
    var highlightPalette: GlowPalette = .violet
    var animateFocusChange = true
    var dimOthers = false
    var dimOpacity: Double = 0.35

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
        highlightEnabled = try c.decodeIfPresent(Bool.self, forKey: .highlightEnabled) ?? d.highlightEnabled
        borderWidth = try c.decodeIfPresent(Double.self, forKey: .borderWidth) ?? d.borderWidth
        cornerRadius = try c.decodeIfPresent(Double.self, forKey: .cornerRadius) ?? d.cornerRadius
        glowRadius = try c.decodeIfPresent(Double.self, forKey: .glowRadius) ?? d.glowRadius
        highlightPalette = (try? c.decodeIfPresent(GlowPalette.self, forKey: .highlightPalette)) ?? d.highlightPalette
        animateFocusChange = try c.decodeIfPresent(Bool.self, forKey: .animateFocusChange) ?? d.animateFocusChange
        dimOthers = try c.decodeIfPresent(Bool.self, forKey: .dimOthers) ?? d.dimOthers
        dimOpacity = try c.decodeIfPresent(Double.self, forKey: .dimOpacity) ?? d.dimOpacity
        wallpaperEnabled = try c.decodeIfPresent(Bool.self, forKey: .wallpaperEnabled) ?? d.wallpaperEnabled
        wallpaperStyle = (try? c.decodeIfPresent(WallpaperStyle.self, forKey: .wallpaperStyle)) ?? d.wallpaperStyle
        wallpaperPalette = (try? c.decodeIfPresent(GlowPalette.self, forKey: .wallpaperPalette)) ?? d.wallpaperPalette
        speed = try c.decodeIfPresent(Double.self, forKey: .speed) ?? d.speed
        density = try c.decodeIfPresent(Double.self, forKey: .density) ?? d.density
        frameRate = try c.decodeIfPresent(Int.self, forKey: .frameRate) ?? d.frameRate
        pauseOnBattery = try c.decodeIfPresent(Bool.self, forKey: .pauseOnBattery) ?? d.pauseOnBattery
    }
}
