import Metal
import XCTest
@testable import Lumen

final class CustomContentTests: XCTestCase {
    func testPaletteCodeRoundTrip() {
        let code = CustomPalette.code(primary: 0xB79CFF, secondary: 0x6A3CF0)
        XCTAssertEqual(code, "LUMEN-B79CFF-6A3CF0")
        let parsed = CustomPalette.parse(" lumen-#b79cff-6a3cf0 ")
        XCTAssertEqual(parsed?.primary, 0xB79CFF)
        XCTAssertEqual(parsed?.secondary, 0x6A3CF0)
        XCTAssertNil(CustomPalette.parse("LUMEN-ZZZZZZ-000000"))
        XCTAssertNil(CustomPalette.parse("B79CFF-6A3CF0"))
    }

    func testCustomPaletteUsesStaticColors() {
        let saved = GlowPalette.customColors
        defer { GlowPalette.customColors = saved }
        GlowPalette.customColors = (0x112233, 0x445566)
        XCTAssertEqual(GlowPalette.custom.hexColors.primary, 0x112233)
        XCTAssertFalse(GlowPalette.presets.contains(.custom))
    }

    func testOldSettingsDecode() throws {
        let json = #"{"wallpaperEnabled":true,"wallpaperStyle":"waves","wallpaperPalette":"ocean","speed":1,"density":0.5,"frameRate":30}"#
        let settings = try JSONDecoder().decode(GlowSettings.self, from: Data(json.utf8))
        XCTAssertEqual(settings.wallpaperStyle, .waves)
        XCTAssertEqual(settings.customPrimary, 0xB79CFF)
        XCTAssertNil(settings.videoPath)
        XCTAssertTrue(settings.savedPalettes.isEmpty)
    }

    func testTemplateShaderCompilesAndBrokenShaderReportsError() throws {
        guard MTLCreateSystemDefaultDevice() != nil else { throw XCTSkip("Brak Metal") }
        XCTAssertNil(NebulaRenderer.compileError(source: NebulaShader.customSource(UserShader.template), fragment: UserShader.entryPoint))
        XCTAssertNotNil(NebulaRenderer(fragment: UserShader.entryPoint, source: NebulaShader.customSource(UserShader.template)))
        let broken = NebulaShader.customSource("fragment float4 lumenFragment(VertexOut in [[stage_in]]) { return oops; }")
        XCTAssertNotNil(NebulaRenderer.compileError(source: broken, fragment: UserShader.entryPoint))
        let wrongName = NebulaShader.customSource("fragment float4 other(VertexOut in [[stage_in]]) { return float4(1.0); }")
        XCTAssertNotNil(NebulaRenderer.compileError(source: wrongName, fragment: UserShader.entryPoint))
    }

    func testEditorErrorLineNumbersAreRelativeToUserCode() {
        let preludeLines = NebulaShader.prelude.components(separatedBy: "\n").count
        let message = "program_source:\(preludeLines + 3):10: error: use of undeclared identifier 'oops'"
        XCTAssertTrue(ShaderEditorView.cleanError(message).hasPrefix("Linia 3:"))
    }

    func testGalleryShadersInRepoCompile() throws {
        guard MTLCreateSystemDefaultDevice() != nil else { throw XCTSkip("Brak Metal") }
        let gallery = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Gallery")
        let index = try JSONDecoder().decode([GalleryEntry].self, from: Data(contentsOf: gallery.appending(path: "index.json")))
        XCTAssertFalse(index.isEmpty)
        for entry in index {
            let code = try String(contentsOf: gallery.appending(path: entry.file), encoding: .utf8)
            XCTAssertNil(NebulaRenderer.compileError(source: NebulaShader.customSource(code), fragment: UserShader.entryPoint), entry.file)
        }
    }

    @MainActor
    func testShaderLibrarySaveLoadDelete() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "LumenShaders-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let library = ShaderLibrary(directory: directory)
        XCTAssertTrue(library.shaders.isEmpty)
        XCTAssertTrue(library.save(UserShader(id: "gallery-a/../b", name: "Test", code: UserShader.template)))
        let reloaded = ShaderLibrary(directory: directory)
        XCTAssertEqual(reloaded.shaders.map(\.name), ["Test"])
        // Niebezpieczne znaki w id nie wychodzą poza katalog.
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path).count, 1)
        reloaded.delete(reloaded.shaders[0])
        XCTAssertTrue(reloaded.shaders.isEmpty)
    }

    func testParticleClockDigits() {
        XCTAssertEqual(ParticleClock.dots(for: "1").count, 10)
        XCTAssertEqual(ParticleClock.columns(for: "12:34"), 29)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let date = Date(timeIntervalSince1970: 3600 * 9 + 60 * 5 + 30) // 09:05:30
        XCTAssertEqual(ParticleClock.timeText(date, calendar: calendar), "09:05")
        let clock = ParticleClock(density: 0.5)
        let size = CGSize(width: 1200, height: 800)
        let particles = clock.particles(date: date, time: 10, in: size, calendar: calendar)
        XCTAssertEqual(particles.count, clock.particleCount)
        // Wszystkie najdłuższe godziny mieszczą się w puli cząsteczek.
        for text in ["00:00", "08:08", "20:00", "23:59"] {
            XCTAssertLessThanOrEqual(ParticleClock.dots(for: text).count * clock.particlesPerDot, clock.particleCount)
        }
        let lit = particles.filter { $0.brightness > 0.5 }
        XCTAssertEqual(lit.count, ParticleClock.dots(for: "09:05").count * clock.particlesPerDot)
        for particle in lit {
            XCTAssertTrue((0...size.width).contains(particle.point.x) && (0...size.height).contains(particle.point.y))
        }
    }

    func testMissingVideoPathDoesNotReplaceSavedSelection() {
        var settings = GlowSettings()
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).mp4")
        settings.videoPath = url.path
        XCTAssertNil(settings.availableVideoURL)
        XCTAssertEqual(settings.videoPath, url.path)
    }

    func testRejectsCorruptGIF() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).gif")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data("invalid".utf8).write(to: url)
        let playable = try await VideoWallpaperView.canPlay(url)
        XCTAssertFalse(playable)
    }

    func testGIFDelayDefaults() async throws {
        // Minimalny GIF 1×1 z dwiema klatkami — opóźnienie 0 traktujemy jak 100 ms.
        let url = FileManager.default.temporaryDirectory.appending(path: "lumen-test-\(UUID().uuidString).gif")
        defer { try? FileManager.default.removeItem(at: url) }
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, "com.compuserve.gif" as CFString, 2, nil))
        let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let image = context.makeImage()!
        for _ in 0..<2 {
            CGImageDestinationAddImage(destination, image, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0]] as CFDictionary)
        }
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        let playable = try await VideoWallpaperView.canPlay(url)
        XCTAssertTrue(playable)
        let result = try XCTUnwrap(GIFFrames.animation(url: url))
        XCTAssertEqual(result.frameCount, 2)
        XCTAssertEqual(result.duration, 0.2, accuracy: 0.001)
        XCTAssertTrue(VideoWallpaperView.isGIF(url))
        XCTAssertFalse(VideoWallpaperView.isGIF(URL(fileURLWithPath: "/a.mp4")))
    }
}
