import XCTest
@testable import Lumen

final class SmokeTests: XCTestCase {
    func testPresetPalettesHaveDistinctColors() {
        for palette in GlowPalette.presets {
            XCTAssertNotEqual(palette.hexColors.primary, palette.hexColors.secondary)
        }
    }

    func testSingleColorWallpaperSurvivesSaving() throws {
        var settings = GlowSettings()
        settings.wallpaperPalette = .custom
        settings.customPrimary = 0xFFFFFF
        settings.customSecondary = 0xFFFFFF
        let saved = try JSONEncoder().encode(settings)
        let restored = try JSONDecoder().decode(GlowSettings.self, from: saved)
        let colors = WallpaperColors(restored.wallpaperPalette,
                                     custom: (restored.customPrimary, restored.customSecondary))
        XCTAssertEqual(restored.wallpaperPalette, .custom)
        XCTAssertEqual(colors.primaryHex, 0xFFFFFF)
        XCTAssertEqual(colors.secondaryHex, 0xFFFFFF)
    }
}
