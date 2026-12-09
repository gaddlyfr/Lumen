import XCTest
@testable import MacGlow

@MainActor
final class SettingsTests: XCTestCase {
    func testDefaults() {
        let settings = GlowSettings()
        XCTAssertTrue(settings.highlightEnabled)
        XCTAssertTrue(settings.wallpaperEnabled)
        XCTAssertEqual(settings.highlightPalette, .violet)
        XCTAssertEqual(settings.frameRate, 30)
        XCTAssertFalse(settings.pauseOnBattery, "Na baterii tapeta domyślnie działa (tryb niskiego zużycia zawsze ją wstrzymuje)")
    }

    func testPersistenceAndChangeCallback() throws {
        let suite = "MacGlowTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = SettingsStore(defaults: defaults)
        var received: [GlowSettings] = []
        store.onChange = { received.append($0) }
        store.settings.wallpaperStyle = .crystals
        store.settings.wallpaperStyle = .crystals // bez zmiany — brak wywołania
        store.settings.borderWidth = 5

        XCTAssertEqual(received.count, 2)
        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertEqual(reloaded.settings.wallpaperStyle, .crystals)
        XCTAssertEqual(reloaded.settings.borderWidth, 5)

        reloaded.reset()
        XCTAssertEqual(SettingsStore(defaults: defaults).settings, GlowSettings())
    }

    func testDecodingToleratesMissingAndUnknownValues() throws {
        let json = #"{"borderWidth": 6, "wallpaperStyle": "unknownStyle", "highlightPalette": "ocean"}"#
        let decoded = try JSONDecoder().decode(GlowSettings.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.borderWidth, 6)
        XCTAssertEqual(decoded.wallpaperStyle, .nebula, "Nieznany styl → domyślny")
        XCTAssertEqual(decoded.highlightPalette, .ocean)
        XCTAssertTrue(decoded.wallpaperEnabled)
    }
}
