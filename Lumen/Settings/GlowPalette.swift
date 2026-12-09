import SwiftUI

/// Zestawy kolorów dla ramki i tapety.
enum GlowPalette: String, CaseIterable, Codable, Identifiable, Sendable {
    case violet, amethyst, ocean, aurora, sunset, rose

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .violet: "Fiolet"
        case .amethyst: "Ametyst"
        case .ocean: "Ocean"
        case .aurora: "Zorza"
        case .sunset: "Zachód"
        case .rose: "Róż"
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
        }
    }

    var primary: Color { Color(hex: hexColors.primary) }
    var secondary: Color { Color(hex: hexColors.secondary) }
    var gradient: LinearGradient {
        LinearGradient(colors: [primary, secondary], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}
