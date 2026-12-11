import SwiftUI

/// Dryfujące gwiazdy połączone liniami, gdy są blisko siebie.
struct Constellation {
    struct Star {
        let x: Double
        let y: Double
        let vx: Double
        let vy: Double
        let radius: Double
        let phase: Double
    }

    struct Link: Equatable {
        let from: Int
        let to: Int
        let strength: Double
    }

    let stars: [Star]

    init(density: Double, seed: UInt64 = 0x5EED) {
        var random = SeededRandom(seed: seed)
        let count = Int(40 + density.clamped(to: 0...1) * 110)
        stars = (0..<count).map { _ in
            Star(
                x: random.unit(),
                y: random.unit(),
                vx: random.range(-0.006, 0.006),
                vy: random.range(-0.006, 0.006),
                radius: random.range(1, 2.8),
                phase: random.range(0, .pi * 2)
            )
        }
    }

    func positions(time: Double, in size: CGSize) -> [CGPoint] {
        stars.map { star in
            CGPoint(x: wrapUnit(star.x + star.vx * time) * size.width, y: wrapUnit(star.y + star.vy * time) * size.height)
        }
    }

    /// Połączenia między gwiazdami bliższymi niż `maxDistance`; siła maleje liniowo z odległością.
    static func links(between points: [CGPoint], maxDistance: Double) -> [Link] {
        guard maxDistance > 0 else { return [] }
        let maxSquared = maxDistance * maxDistance
        var result: [Link] = []
        for i in points.indices {
            for j in (i + 1)..<points.count {
                let dx = points[i].x - points[j].x
                let dy = points[i].y - points[j].y
                let squared = dx * dx + dy * dy
                if squared < maxSquared {
                    result.append(Link(from: i, to: j, strength: 1 - squared.squareRoot() / maxDistance))
                }
            }
        }
        return result
    }
}

struct ConstellationCanvas: View {
    let constellation: Constellation
    let time: Double
    let palette: WallpaperColors

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .radialGradient(
                    Gradient(colors: [palette.secondary.opacity(0.22), .clear]),
                    center: CGPoint(x: size.width * 0.3, y: size.height * 0.25),
                    startRadius: 0,
                    endRadius: max(size.width, size.height) * 0.8
                )
            )

            let points = constellation.positions(time: time, in: size)
            let maxDistance = min(size.width, size.height) * 0.14
            // Linie grupujemy w 4 poziomy przezroczystości — mniej wywołań rysowania.
            var buckets = Array(repeating: Path(), count: 4)
            for link in Constellation.links(between: points, maxDistance: maxDistance) {
                let bucket = min(3, Int(link.strength * 4))
                buckets[bucket].move(to: points[link.from])
                buckets[bucket].addLine(to: points[link.to])
            }
            for (index, path) in buckets.enumerated() {
                context.stroke(path, with: .color(palette.primary.opacity(0.08 + Double(index) * 0.12)), lineWidth: 0.8)
            }

            for (star, point) in zip(constellation.stars, points) {
                let twinkle = 0.6 + 0.4 * sin(time * 1.3 + star.phase)
                let glow = star.radius * 5
                context.fill(
                    Path(ellipseIn: CGRect(x: point.x - glow, y: point.y - glow, width: glow * 2, height: glow * 2)),
                    with: .radialGradient(Gradient(colors: [palette.secondary.opacity(0.45 * twinkle), .clear]),
                                          center: point, startRadius: 0, endRadius: glow)
                )
                context.fill(
                    Path(ellipseIn: CGRect(x: point.x - star.radius, y: point.y - star.radius, width: star.radius * 2, height: star.radius * 2)),
                    with: .color(palette.primary.opacity(twinkle))
                )
            }
        }
    }
}
