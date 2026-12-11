import Foundation

enum WallpaperStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case nebula, aurora, waves, crystals, cave, constellation
    case matrix, blackHole, lava, pixelOcean, galaxy, synthwave, particleClock
    case video, customShader

    var id: String { rawValue }

    var title: String { title(in: .main) }

    func title(in bundle: Bundle) -> String {
        switch self {
        case .nebula: String(localized: "Mgławica", bundle: bundle)
        case .aurora: String(localized: "Zorza", bundle: bundle)
        case .waves: String(localized: "Fale", bundle: bundle)
        case .crystals: String(localized: "Kryształy", bundle: bundle)
        case .cave: String(localized: "Kryształowa jaskinia", bundle: bundle)
        case .constellation: String(localized: "Konstelacja", bundle: bundle)
        case .matrix: String(localized: "Deszcz kodu", bundle: bundle)
        case .blackHole: String(localized: "Czarna dziura", bundle: bundle)
        case .lava: String(localized: "Lampa lawa", bundle: bundle)
        case .pixelOcean: String(localized: "Pikselowy ocean", bundle: bundle)
        case .galaxy: String(localized: "Galaktyka", bundle: bundle)
        case .synthwave: String(localized: "Synthwave", bundle: bundle)
        case .particleClock: String(localized: "Zegar z cząsteczek", bundle: bundle)
        case .video: String(localized: "Własne wideo", bundle: bundle)
        case .customShader: String(localized: "Własny shader", bundle: bundle)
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
        case .matrix: "chevron.left.forwardslash.chevron.right"
        case .blackHole: "circle.circle.fill"
        case .lava: "drop.fill"
        case .pixelOcean: "square.grid.3x3.fill"
        case .galaxy: "hurricane"
        case .synthwave: "sun.horizon.fill"
        case .particleClock: "clock.fill"
        case .video: "film"
        case .customShader: "wand.and.stars"
        }
    }

    /// Nazwa funkcji shadera Metal dla stylów renderowanych na GPU (nil = Canvas).
    var shaderFragment: String? {
        switch self {
        case .nebula: "nebulaFragment"
        case .aurora: "auroraFragment"
        case .waves: "wavesFragment"
        case .matrix: "matrixFragment"
        case .blackHole: "blackHoleFragment"
        case .lava: "lavaFragment"
        case .pixelOcean: "pixelOceanFragment"
        case .galaxy: "galaxyFragment"
        case .synthwave: "synthwaveFragment"
        case .crystals, .cave, .constellation, .particleClock, .video, .customShader: nil
        }
    }

    /// Style wbudowane (bez własnego wideo i shadera, które wymagają pliku).
    static var builtIn: [WallpaperStyle] { allCases.filter { $0 != .video && $0 != .customShader } }
}

/// Ustawienia tapety Lumen (zapisywane w UserDefaults jako JSON). Nieznane klucze ze starszych wersji są pomijane.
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
    // Własne kolory (1.3.0)
    var customPrimary: UInt32 = 0xB79CFF
    var customSecondary: UInt32 = 0x6A3CF0
    var savedPalettes: [CustomPalette] = []
    // Własne wideo/GIF i własny shader (1.3.0)
    var videoPath: String?
    var customShaderID: String?

    var availableVideoURL: URL? {
        guard let videoPath, FileManager.default.isReadableFile(atPath: videoPath) else { return nil }
        return URL(fileURLWithPath: videoPath)
    }

    var automation = WallpaperAutomation()
    var desktop = DesktopOptions()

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
        customPrimary = try c.decodeIfPresent(UInt32.self, forKey: .customPrimary) ?? d.customPrimary
        customSecondary = try c.decodeIfPresent(UInt32.self, forKey: .customSecondary) ?? d.customSecondary
        savedPalettes = (try? c.decodeIfPresent([CustomPalette].self, forKey: .savedPalettes)) ?? []
        videoPath = try c.decodeIfPresent(String.self, forKey: .videoPath)
        customShaderID = try c.decodeIfPresent(String.self, forKey: .customShaderID)
        automation = (try? c.decodeIfPresent(WallpaperAutomation.self, forKey: .automation)) ?? d.automation
        desktop = (try? c.decodeIfPresent(DesktopOptions.self, forKey: .desktop)) ?? d.desktop
    }
}
