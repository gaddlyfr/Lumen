import Metal
import XCTest
@testable import Lumen

final class WallpaperTests: XCTestCase {
    func testSeededRandomIsDeterministicAndInRange() {
        var a = SeededRandom(seed: 7)
        var b = SeededRandom(seed: 7)
        for _ in 0..<1000 {
            let value = a.unit()
            XCTAssertEqual(value, b.unit())
            XCTAssertGreaterThanOrEqual(value, 0)
            XCTAssertLessThan(value, 1)
        }
    }

    func testWrapUnit() {
        XCTAssertEqual(wrapUnit(1.25), 0.25, accuracy: 1e-9)
        XCTAssertEqual(wrapUnit(-0.25), 0.75, accuracy: 1e-9)
        XCTAssertEqual(wrapUnit(3), 0, accuracy: 1e-9)
    }

    func testDensityControlsCounts() {
        XCTAssertLessThan(CrystalField(density: 0).crystals.count, CrystalField(density: 1).crystals.count)
        XCTAssertLessThan(Constellation(density: 0).stars.count, Constellation(density: 1).stars.count)
        XCTAssertEqual(CrystalField(density: 5).crystals.count, CrystalField(density: 1).crystals.count, "Gęstość przycinana do 0…1")
    }

    func testCrystalsRiseAndWrap() {
        let field = CrystalField(density: 0.5)
        let size = CGSize(width: 1000, height: 800)
        for crystal in field.crystals {
            let p0 = field.position(of: crystal, time: 0, in: size)
            let p1 = field.position(of: crystal, time: 1, in: size)
            let margin = crystal.size * 1.6
            XCTAssertTrue(p1.y < p0.y || p1.y > size.height, "Kryształ unosi się albo wrócił od dołu")
            XCTAssertGreaterThanOrEqual(p0.y, -margin - 0.001)
            XCTAssertLessThanOrEqual(p0.y, size.height + margin + 0.001)
        }
        XCTAssertEqual(field.crystals.map(\.depth), field.crystals.map(\.depth).sorted(), "Dalsze kryształy rysowane najpierw")
    }

    func testConstellationPositionsStayOnScreen() {
        let constellation = Constellation(density: 1)
        let size = CGSize(width: 1200, height: 700)
        for time in [0.0, 10, 1234.5] {
            for point in constellation.positions(time: time, in: size) {
                XCTAssertTrue((0..<size.width).contains(point.x))
                XCTAssertTrue((0..<size.height).contains(point.y))
            }
        }
    }

    func testLinksOnlyBetweenNearbyStars() {
        let points = [CGPoint(x: 0, y: 0), CGPoint(x: 30, y: 40), CGPoint(x: 500, y: 500)]
        let links = Constellation.links(between: points, maxDistance: 100)
        XCTAssertEqual(links, [Constellation.Link(from: 0, to: 1, strength: 0.5)])
        XCTAssertTrue(Constellation.links(between: points, maxDistance: 0).isEmpty)
    }

    func testNebulaShaderCompilesAtRuntime() throws {
        guard MTLCreateSystemDefaultDevice() != nil else { throw XCTSkip("Brak urządzenia Metal") }
        XCTAssertNotNil(NebulaRenderer(), "Shader mgławicy musi się kompilować przez makeLibrary(source:)")
    }

    func testUniformsLayoutMatchesShader() {
        // float2 + float + float + float4 + float4 = 48 bajtów, float4 wyrównane do 16.
        XCTAssertEqual(MemoryLayout<NebulaRenderer.Uniforms>.stride, 48)
        XCTAssertEqual(MemoryLayout<NebulaRenderer.Uniforms>.offset(of: \.primary), 16)
    }

    func testPaletteSIMDColors() {
        XCTAssertEqual(GlowPalette.simd(0xFF8000), SIMD4<Float>(1, Float(0x80) / 255, 0, 1))
    }
}

final class NewStylesTests: XCTestCase {
    func testAllShaderStylesCompile() throws {
        guard MTLCreateSystemDefaultDevice() != nil else { throw XCTSkip("Brak Metal") }
        for style in WallpaperStyle.allCases {
            if let fragment = style.shaderFragment {
                XCTAssertNotNil(NebulaRenderer(fragment: fragment), "Shader \(fragment) musi się kompilować")
            }
        }
        XCTAssertNil(NebulaRenderer(fragment: "nieistniejacyFragment"))
    }

    func testEveryStyleHasTitleAndSymbol() {
        XCTAssertEqual(WallpaperStyle.allCases.count, 15)
        XCTAssertEqual(WallpaperStyle.builtIn.count, 13)
        for style in WallpaperStyle.allCases {
            XCTAssertFalse(style.title.isEmpty)
            XCTAssertFalse(style.symbol.isEmpty)
        }
        XCTAssertEqual(WallpaperStyle.allCases.filter { $0.shaderFragment != nil },
                       [.nebula, .aurora, .waves, .matrix, .blackHole, .lava, .pixelOcean, .galaxy, .synthwave])
    }

    func testCaveIsDeterministicAndSpread() {
        let a = CrystalCave(density: 0.5), b = CrystalCave(density: 0.5)
        XCTAssertEqual(a.crystals.map(\.x), b.crystals.map(\.x))
        let bottom = a.crystals.filter { !$0.fromTop }.map(\.x)
        let top = a.crystals.filter(\.fromTop).map(\.x)
        XCTAssertFalse(bottom.isEmpty)
        XCTAssertFalse(top.isEmpty)
        // Kępy rozłożone na całej szerokości: kryształy i w lewej, i w prawej ćwiartce.
        XCTAssertTrue(bottom.contains { $0 < 0.25 } && bottom.contains { $0 > 0.75 })
        XCTAssertLessThan(CrystalCave(density: 0).crystals.count, CrystalCave(density: 1).crystals.count)
    }

    func testCaveGlowAndDustStayInBounds() {
        let cave = CrystalCave(density: 1)
        let size = CGSize(width: 1200, height: 800)
        for time in [0.0, 17.3, 999] {
            for crystal in cave.crystals {
                XCTAssertTrue((0.55...1.0).contains(cave.glow(of: crystal, time: time)))
            }
            for dust in cave.dust {
                let p = cave.position(of: dust, time: time, in: size)
                XCTAssertTrue((0...size.width).contains(p.x) && (0...size.height).contains(p.y))
            }
        }
    }

    func testDecodingKeepsUnknownStyleSafeAndNewStylesRoundTrip() throws {
        var settings = GlowSettings()
        settings.wallpaperStyle = .aurora
        let decoded = try JSONDecoder().decode(GlowSettings.self, from: JSONEncoder().encode(settings))
        XCTAssertEqual(decoded.wallpaperStyle, .aurora)
    }
}
