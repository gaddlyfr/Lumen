import SwiftUI

/// Unoszące się kryształy i migoczące iskry.
struct CrystalField {
    struct Crystal {
        let x: Double
        let startY: Double
        let size: Double
        let drift: Double
        let sway: Double
        let phase: Double
        let tilt: Double
        let depth: Double
    }

    struct Sparkle {
        let x: Double
        let y: Double
        let size: Double
        let phase: Double
        let speed: Double
    }

    let crystals: [Crystal]
    let sparkles: [Sparkle]

    init(density: Double, seed: UInt64 = 0xC0FFEE) {
        var random = SeededRandom(seed: seed)
        let crystalCount = Int(5 + density.clamped(to: 0...1) * 13)
        let sparkleCount = Int(25 + density.clamped(to: 0...1) * 70)
        crystals = (0..<crystalCount).map { _ in
            let depth = random.range(0.35, 1)
            return Crystal(
                x: random.range(0.04, 0.96),
                startY: random.unit(),
                size: random.range(28, 95) * depth,
                drift: random.range(0.004, 0.012) * depth,
                sway: random.range(0.15, 0.45),
                phase: random.range(0, .pi * 2),
                tilt: random.range(-0.5, 0.5),
                depth: depth
            )
        }
        .sorted { $0.depth < $1.depth } // dalsze najpierw
        sparkles = (0..<sparkleCount).map { _ in
            Sparkle(
                x: random.unit(),
                y: random.unit(),
                size: random.range(2, 9),
                phase: random.range(0, .pi * 2),
                speed: random.range(0.6, 2.2)
            )
        }
    }

    /// Pozycja kryształu w czasie: powoli unosi się w górę i lekko kołysze, po wyjściu wraca od dołu.
    func position(of crystal: Crystal, time: Double, in size: CGSize) -> CGPoint {
        let margin = crystal.size * 1.6
        let progress = wrapUnit(crystal.startY + time * crystal.drift)
        let x = (crystal.x + sin(time * crystal.sway + crystal.phase) * 0.015) * size.width
        let y = (1 - progress) * (size.height + 2 * margin) - margin
        return CGPoint(x: x, y: y)
    }

    func rotation(of crystal: Crystal, time: Double) -> Double {
        crystal.tilt + sin(time * 0.25 + crystal.phase) * 0.18
    }

    /// Wierzchołki kryształu w jednostkach (środek 0,0, wysokość 2).
    static let outline: [CGPoint] = [
        CGPoint(x: 0, y: -1), CGPoint(x: 0.55, y: -0.38), CGPoint(x: 0.55, y: 0.38),
        CGPoint(x: 0, y: 1), CGPoint(x: -0.55, y: 0.38), CGPoint(x: -0.55, y: -0.38),
    ]
}

struct CrystalFieldCanvas: View {
    let field: CrystalField
    let time: Double
    let palette: WallpaperColors

    var body: some View {
        Canvas { context, size in
            // Tło: czerń z delikatną poświatą u dołu.
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .radialGradient(
                    Gradient(colors: [palette.secondary.opacity(0.32), palette.secondary.opacity(0.08), .clear]),
                    center: CGPoint(x: size.width / 2, y: size.height * 1.05),
                    startRadius: 0,
                    endRadius: max(size.width, size.height) * 0.85
                )
            )

            for sparkle in field.sparkles {
                let alpha = 0.25 + 0.75 * max(0, sin(time * sparkle.speed + sparkle.phase))
                let center = CGPoint(x: sparkle.x * size.width, y: sparkle.y * size.height)
                context.fill(sparklePath(center: center, radius: sparkle.size), with: .color(palette.primary.opacity(alpha * 0.8)))
            }

            for crystal in field.crystals {
                let center = field.position(of: crystal, time: time, in: size)
                let s = crystal.size
                context.fill(
                    Path(ellipseIn: CGRect(x: center.x - s * 2.2, y: center.y - s * 2.2, width: s * 4.4, height: s * 4.4)),
                    with: .radialGradient(
                        Gradient(colors: [palette.secondary.opacity(0.35 * crystal.depth), .clear]),
                        center: center, startRadius: 0, endRadius: s * 2.2
                    )
                )
                var local = context
                local.translateBy(x: center.x, y: center.y)
                local.rotate(by: .radians(field.rotation(of: crystal, time: time)))
                local.scaleBy(x: s, y: s)
                drawCrystal(in: &local, depth: crystal.depth)
            }
        }
    }

    private func drawCrystal(in context: inout GraphicsContext, depth: Double) {
        let points = CrystalField.outline
        var silhouette = Path()
        silhouette.addLines(points)
        silhouette.closeSubpath()
        context.fill(silhouette, with: .linearGradient(
            Gradient(colors: [palette.primary.opacity(0.95 * depth), palette.secondary.opacity(0.9 * depth)]),
            startPoint: CGPoint(x: -0.5, y: -1), endPoint: CGPoint(x: 0.5, y: 1)
        ))
        // Jaśniejsza środkowa faseta.
        var center = Path()
        center.addLines([CGPoint(x: 0, y: -1), CGPoint(x: 0.2, y: -0.42), CGPoint(x: 0.2, y: 0.42),
                         CGPoint(x: 0, y: 1), CGPoint(x: -0.2, y: 0.42), CGPoint(x: -0.2, y: -0.42)])
        center.closeSubpath()
        context.fill(center, with: .color(.white.opacity(0.18 * depth)))
        // Ciemniejsza prawa strona.
        var right = Path()
        right.addLines([CGPoint(x: 0.2, y: -0.42), CGPoint(x: 0.55, y: -0.38), CGPoint(x: 0.55, y: 0.38), CGPoint(x: 0.2, y: 0.42), CGPoint(x: 0, y: 1)])
        right.closeSubpath()
        context.fill(right, with: .color(.black.opacity(0.25)))
        context.stroke(silhouette, with: .color(palette.primary.opacity(0.7 * depth)), lineWidth: 0.03)
    }

    private func sparklePath(center: CGPoint, radius: Double) -> Path {
        let inner = radius * 0.2
        var path = Path()
        path.move(to: CGPoint(x: center.x, y: center.y - radius))
        path.addQuadCurve(to: CGPoint(x: center.x + radius, y: center.y), control: CGPoint(x: center.x + inner, y: center.y - inner))
        path.addQuadCurve(to: CGPoint(x: center.x, y: center.y + radius), control: CGPoint(x: center.x + inner, y: center.y + inner))
        path.addQuadCurve(to: CGPoint(x: center.x - radius, y: center.y), control: CGPoint(x: center.x - inner, y: center.y + inner))
        path.addQuadCurve(to: CGPoint(x: center.x, y: center.y - radius), control: CGPoint(x: center.x - inner, y: center.y - inner))
        return path
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
