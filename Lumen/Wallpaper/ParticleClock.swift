import SwiftUI

/// Zegar z cząsteczek: punkty układają się w godzinę (HH:MM), a przy zmianie minuty przepływają do nowych cyfr.
/// Wszystkie pozycje to czyste funkcje czasu — łatwe do testowania.
struct ParticleClock {
    /// Czcionka 5×7: każdy wiersz to 5 bitów (od lewej).
    static let font: [Character: [UInt8]] = [
        "0": [0b01110, 0b10001, 0b10011, 0b10101, 0b11001, 0b10001, 0b01110],
        "1": [0b00100, 0b01100, 0b00100, 0b00100, 0b00100, 0b00100, 0b01110],
        "2": [0b01110, 0b10001, 0b00001, 0b00010, 0b00100, 0b01000, 0b11111],
        "3": [0b11110, 0b00001, 0b00001, 0b01110, 0b00001, 0b00001, 0b11110],
        "4": [0b00010, 0b00110, 0b01010, 0b10010, 0b11111, 0b00010, 0b00010],
        "5": [0b11111, 0b10000, 0b11110, 0b00001, 0b00001, 0b10001, 0b01110],
        "6": [0b00110, 0b01000, 0b10000, 0b11110, 0b10001, 0b10001, 0b01110],
        "7": [0b11111, 0b00001, 0b00010, 0b00100, 0b01000, 0b01000, 0b01000],
        "8": [0b01110, 0b10001, 0b10001, 0b01110, 0b10001, 0b10001, 0b01110],
        "9": [0b01110, 0b10001, 0b10001, 0b01111, 0b00001, 0b00010, 0b01100],
        ":": [0b00000, 0b00100, 0b00100, 0b00000, 0b00100, 0b00100, 0b00000],
    ]

    /// Każdy „piksel” cyfry to kilka cząsteczek — wygląda gęściej.
    let particlesPerDot: Int
    let particleCount: Int
    private let seeds: [(dx: Double, dy: Double, phase: Double, size: Double)]

    init(density: Double) {
        let clamped = min(max(density, 0), 1)
        particlesPerDot = 2 + Int(clamped * 3)
        // Najwięcej zapalonych punktów ma „08:08”: 2×(17+17)+4 — zapas na każdy czas.
        particleCount = 90 * particlesPerDot
        var random = SeededRandom(seed: 99)
        var list: [(dx: Double, dy: Double, phase: Double, size: Double)] = []
        for _ in 0..<particleCount {
            let dx: Double = random.unit() - 0.5
            let dy: Double = random.unit() - 0.5
            let phase: Double = random.unit() * Double.pi * 2
            let size: Double = 0.6 + random.unit() * 0.8
            list.append((dx, dy, phase, size))
        }
        seeds = list
    }

    /// Zapalone punkty tekstu w jednostkach siatki (kolumna, wiersz); znaki oddzielone kolumną przerwy.
    static func dots(for text: String) -> [CGPoint] {
        var result: [CGPoint] = []
        var column = 0
        for character in text {
            guard let rows = font[character] else { column += 6; continue }
            for (row, bits) in rows.enumerated() {
                for bit in 0..<5 where bits & (1 << (4 - bit)) != 0 {
                    result.append(CGPoint(x: column + bit, y: row))
                }
            }
            column += 6
        }
        return result
    }

    static func timeText(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }

    /// Szerokość tekstu w kolumnach siatki.
    static func columns(for text: String) -> Int { text.count * 6 - 1 }

    /// Pozycja docelowa cząsteczki `index` dla tekstu, w punktach ekranu. Nadmiarowe cząsteczki krążą jako pył.
    func target(index: Int, dots: [CGPoint], columns: Int, in size: CGSize, time: Double) -> (point: CGPoint, isDust: Bool) {
        let seed = seeds[index]
        let cell = min(size.width * 0.6 / Double(columns), size.height * 0.4 / 7)
        let origin = CGPoint(x: (size.width - cell * Double(columns)) / 2, y: (size.height - cell * 7) / 2)
        let dotIndex = index / particlesPerDot
        if dotIndex < dots.count {
            let dot = dots[dotIndex]
            let wobble = cell * 0.18
            return (CGPoint(
                x: origin.x + (dot.x + 0.5 + seed.dx * 0.7) * cell + cos(time * 0.9 + seed.phase) * wobble,
                y: origin.y + (dot.y + 0.5 + seed.dy * 0.7) * cell + sin(time * 1.1 + seed.phase) * wobble
            ), false)
        }
        // Pył: powolny dryf po całym ekranie.
        let x = wrapUnit(seed.dx + 0.5 + time * 0.004 * (seed.size - 0.4))
        let y = wrapUnit(seed.dy + 0.5 + sin(time * 0.05 + seed.phase) * 0.05)
        return (CGPoint(x: x * size.width, y: y * size.height), true)
    }

    struct Particle { let point: CGPoint; let size: Double; let brightness: Double }

    /// Cząsteczki w chwili `date`. W pierwszych 1,6 s minuty przepływają z poprzedniej godziny do nowej.
    func particles(date: Date, time: Double, in size: CGSize, calendar: Calendar = .current) -> [Particle] {
        let current = Self.timeText(date, calendar: calendar)
        let previous = Self.timeText(date.addingTimeInterval(-60), calendar: calendar)
        let second = Double(calendar.component(.second, from: date)) + date.timeIntervalSince1970.truncatingRemainder(dividingBy: 1)
        let progress = min(max(second / 1.6, 0), 1)
        let eased = progress < 0.5 ? 2 * progress * progress : 1 - pow(-2 * progress + 2, 2) / 2
        let currentDots = Self.dots(for: current), previousDots = Self.dots(for: previous)
        let columns = Self.columns(for: current)

        return (0..<particleCount).map { index in
            let to = target(index: index, dots: currentDots, columns: columns, in: size, time: time)
            let from = target(index: index, dots: previousDots, columns: columns, in: size, time: time)
            let point = CGPoint(x: from.point.x + (to.point.x - from.point.x) * eased,
                                y: from.point.y + (to.point.y - from.point.y) * eased)
            let dust = to.isDust && (from.isDust || eased > 0.5)
            return Particle(point: point, size: seeds[index].size * (dust ? 1.2 : 2.2), brightness: dust ? 0.25 : 0.95)
        }
    }
}

struct ParticleClockCanvas: View {
    let clock: ParticleClock
    let date: Date
    let time: Double
    let palette: WallpaperColors

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))
            // Poświata pod cyframi.
            let glow = Gradient(colors: [palette.secondary.opacity(0.25), .clear])
            context.fill(Path(ellipseIn: CGRect(x: size.width * 0.15, y: size.height * 0.25, width: size.width * 0.7, height: size.height * 0.5)),
                         with: .radialGradient(glow, center: CGPoint(x: size.width / 2, y: size.height / 2), startRadius: 0, endRadius: size.width * 0.4))
            for particle in clock.particles(date: date, time: time, in: size) {
                let rect = CGRect(x: particle.point.x - particle.size, y: particle.point.y - particle.size,
                                  width: particle.size * 2, height: particle.size * 2)
                let color = particle.brightness > 0.5 ? palette.primary : palette.secondary
                context.fill(Path(ellipseIn: rect), with: .color(color.opacity(particle.brightness)))
            }
        }
    }
}
