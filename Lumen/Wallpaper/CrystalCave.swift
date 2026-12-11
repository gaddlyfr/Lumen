import SwiftUI

/// Kryształowa jaskinia: kępy kryształów z dołu i z góry ekranu, pulsujące światło i unoszący się pył.
struct CrystalCave {
    struct Crystal {
        /// Pozycja podstawy (0…1 szerokości).
        let x: Double
        let fromTop: Bool
        /// Długość jako ułamek wysokości ekranu.
        let length: Double
        let width: Double
        let tilt: Double
        let depth: Double
        let phase: Double
    }

    struct Dust {
        let x: Double
        let y: Double
        let speed: Double
        let size: Double
        let phase: Double
    }

    let crystals: [Crystal]
    let dust: [Dust]

    init(density: Double, seed: UInt64 = 0xCA7E) {
        var random = SeededRandom(seed: seed)
        let density = density.clamped(to: 0...1)
        var crystals: [Crystal] = []
        let clusters = Int(5 + density * 5)
        for clusterIndex in 0..<clusters * 2 {
            let fromTop = clusterIndex % 2 == 1
            // Równomiernie: każda kępa ma swój odcinek szerokości ekranu, w nim losowe położenie.
            let slot = Double(clusterIndex / 2)
            let center = (slot + random.range(0.15, 0.85)) / Double(clusters)
            let count = Int(random.range(3, 6.99))
            let scale = fromTop ? random.range(0.35, 0.65) : random.range(0.6, 1)
            for _ in 0..<count {
                let tilt = random.range(-0.55, 0.55)
                crystals.append(Crystal(
                    x: center + random.range(-0.035, 0.035),
                    fromTop: fromTop,
                    length: random.range(0.08, 0.3) * scale,
                    width: random.range(0.16, 0.26),
                    tilt: tilt,
                    depth: random.range(0.45, 1),
                    phase: random.range(0, .pi * 2)
                ))
            }
        }
        // Dłuższe (bliższe) rysowane na końcu.
        self.crystals = crystals.sorted { $0.depth < $1.depth }
        dust = (0..<Int(40 + density * 80)).map { _ in
            Dust(x: random.unit(), y: random.unit(), speed: random.range(0.004, 0.015),
                 size: random.range(0.8, 2.4), phase: random.range(0, .pi * 2))
        }
    }

    /// Jasność kryształu w czasie (łagodny puls 0,55…1).
    func glow(of crystal: Crystal, time: Double) -> Double {
        0.775 + 0.225 * sin(time * 0.6 + crystal.phase)
    }

    /// Pył unosi się powoli w górę i lekko faluje na boki.
    func position(of particle: Dust, time: Double, in size: CGSize) -> CGPoint {
        let y = 1 - wrapUnit(particle.y + time * particle.speed)
        let x = wrapUnit(particle.x + sin(time * 0.3 + particle.phase) * 0.01)
        return CGPoint(x: x * size.width, y: y * size.height)
    }
}

struct CrystalCaveCanvas: View {
    let cave: CrystalCave
    let time: Double
    let palette: WallpaperColors

    var body: some View {
        Canvas { context, size in
            let full = Path(CGRect(origin: .zero, size: size))
            context.fill(full, with: .color(.black))
            // Poświata z dołu i z góry — wnętrze jaskini.
            for (y, strength) in [(size.height * 1.05, 0.30), (-size.height * 0.05, 0.16)] {
                context.fill(full, with: .radialGradient(
                    Gradient(colors: [palette.secondary.opacity(strength), .clear]),
                    center: CGPoint(x: size.width / 2, y: y), startRadius: 0, endRadius: max(size.width, size.height) * 0.75
                ))
            }

            for particle in cave.dust {
                let point = cave.position(of: particle, time: time, in: size)
                let alpha = 0.3 + 0.4 * max(0, sin(time * 1.1 + particle.phase))
                let r = particle.size
                context.fill(Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2)),
                             with: .color(palette.primary.opacity(alpha)))
            }

            for crystal in cave.crystals {
                let glow = cave.glow(of: crystal, time: time)
                let length = crystal.length * size.height
                let width = length * crystal.width
                let base = CGPoint(x: crystal.x * size.width, y: crystal.fromTop ? -4 : size.height + 4)
                // Poświata u podstawy.
                context.fill(
                    Path(ellipseIn: CGRect(x: base.x - length * 0.7, y: base.y - length * 0.7, width: length * 1.4, height: length * 1.4)),
                    with: .radialGradient(Gradient(colors: [palette.secondary.opacity(0.28 * glow * crystal.depth), .clear]),
                                          center: base, startRadius: 0, endRadius: length * 0.7)
                )
                var local = context
                local.translateBy(x: base.x, y: base.y)
                local.rotate(by: .radians(crystal.tilt + (crystal.fromTop ? .pi : 0)))
                drawPrism(in: &local, length: length, width: width, glow: glow, depth: crystal.depth)
            }
        }
    }

    /// Wysoki, sześciokątny kryształ rosnący od (0,0) w górę (oś Y w dół, więc ujemne y).
    private func drawPrism(in context: inout GraphicsContext, length: Double, width: Double, glow: Double, depth: Double) {
        let half = width / 2
        let shoulder = -length + width * 0.9
        var outline = Path()
        outline.addLines([CGPoint(x: -half, y: 0), CGPoint(x: -half, y: shoulder), CGPoint(x: 0, y: -length),
                          CGPoint(x: half, y: shoulder), CGPoint(x: half, y: 0)])
        outline.closeSubpath()
        context.fill(outline, with: .linearGradient(
            Gradient(colors: [palette.primary.opacity(0.95 * glow * depth), palette.secondary.opacity(0.85 * depth)]),
            startPoint: CGPoint(x: 0, y: -length), endPoint: CGPoint(x: 0, y: 0)
        ))
        // Jasna środkowa faseta i ciemniejszy prawy bok.
        var center = Path()
        center.addLines([CGPoint(x: -half * 0.35, y: 0), CGPoint(x: -half * 0.35, y: shoulder), CGPoint(x: 0, y: -length),
                         CGPoint(x: half * 0.35, y: shoulder), CGPoint(x: half * 0.35, y: 0)])
        center.closeSubpath()
        context.fill(center, with: .color(.white.opacity(0.16 * glow)))
        var right = Path()
        right.addLines([CGPoint(x: half * 0.35, y: 0), CGPoint(x: half * 0.35, y: shoulder), CGPoint(x: 0, y: -length),
                        CGPoint(x: half, y: shoulder), CGPoint(x: half, y: 0)])
        right.closeSubpath()
        context.fill(right, with: .color(.black.opacity(0.28)))
        context.stroke(outline, with: .color(palette.primary.opacity(0.6 * glow * depth)), lineWidth: 1)
    }
}
