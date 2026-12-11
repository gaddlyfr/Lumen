import SwiftUI

/// Zestawy kolorów dla ramki i tapety.
enum GlowPalette: String, CaseIterable, Codable, Identifiable, Sendable {
    case violet, amethyst, ocean, aurora, sunset, rose, custom

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .violet: "Fiolet"
        case .amethyst: "Ametyst"
        case .ocean: "Ocean"
        case .aurora: "Zorza"
        case .sunset: "Zachód"
        case .rose: "Róż"
        case .custom: "Własne kolory"
        }
    }

    /// Kolor jasny (krawędzie, iskry) i ciemny (głębia).
    var hexColors: (primary: UInt32, secondary: UInt32) {
        switch self {
        case .violet: (0xB79CFF, 0x6A3CF0)
        case .amethyst: (0xE0B0FF, 0x7B2CBF)
        case .ocean: (0x7CC4FF, 0x3D5AFE)
        case .aurora: (0x6BFFD1, 0x7C5CFF)
        case .sunset: (0xFFB36B, 0xE0407B)
        case .rose: (0xFF9CE0, 0xA23CF0)
        case .custom: Self.customColors
        }
    }

    /// Kolory palety „Własne” — ustawiane przez aplikację z ustawień (wygaszacz ma swoje).
    nonisolated(unsafe) static var customColors: (primary: UInt32, secondary: UInt32) = (0xB79CFF, 0x6A3CF0)

    /// Palety gotowe (bez „Własne”).
    static var presets: [GlowPalette] { allCases.filter { $0 != .custom } }

    var primary: Color { Color(hex: hexColors.primary) }
    var secondary: Color { Color(hex: hexColors.secondary) }
    var gradient: LinearGradient {
        LinearGradient(colors: [primary, secondary], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

struct WallpaperColors: Equatable {
    let primaryHex: UInt32
    let secondaryHex: UInt32

    init(_ palette: GlowPalette, custom: (UInt32, UInt32)? = nil) {
        let values = palette == .custom ? (custom ?? palette.hexColors) : palette.hexColors
        primaryHex = values.0
        secondaryHex = values.1
    }

    var primary: Color { Color(hex: primaryHex) }
    var secondary: Color { Color(hex: secondaryHex) }
}

/// Zapisana własna paleta. Kod do udostępniania: `LUMEN-B79CFF-6A3CF0`.
struct CustomPalette: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    var primary: UInt32
    var secondary: UInt32

    var shareCode: String { Self.code(primary: primary, secondary: secondary) }

    static func code(primary: UInt32, secondary: UInt32) -> String {
        String(format: "LUMEN-%06X-%06X", primary & 0xFFFFFF, secondary & 0xFFFFFF)
    }

    /// Czyta kod `LUMEN-XXXXXX-XXXXXX` (wielkość liter, spacje i znak # nie mają znaczenia).
    static func parse(_ code: String) -> (primary: UInt32, secondary: UInt32)? {
        let cleaned = code.uppercased().replacingOccurrences(of: "#", with: "").replacingOccurrences(of: " ", with: "")
        let parts = cleaned.split(separator: "-")
        guard parts.count == 3, parts[0] == "LUMEN", parts[1].count == 6, parts[2].count == 6,
              let a = UInt32(parts[1], radix: 16), let b = UInt32(parts[2], radix: 16) else { return nil }
        return (a, b)
    }
}

extension Color {
    /// Kolor jako 0xRRGGBB (sRGB).
    var hexValue: UInt32 {
        let color = NSColor(self).usingColorSpace(.sRGB) ?? .black
        let r = UInt32((color.redComponent * 255).rounded()), g = UInt32((color.greenComponent * 255).rounded()), b = UInt32((color.blueComponent * 255).rounded())
        return (min(r, 255) << 16) | (min(g, 255) << 8) | min(b, 255)
    }
}
