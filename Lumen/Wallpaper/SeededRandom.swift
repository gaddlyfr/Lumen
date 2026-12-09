import Foundation

/// Deterministyczny generator (SplitMix64) — tapeta wygląda tak samo po każdym uruchomieniu.
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func unit() -> Double {
        Double(next() >> 11) / Double(1 << 53)
    }

    mutating func range(_ lower: Double, _ upper: Double) -> Double {
        lower + (upper - lower) * unit()
    }
}

/// Zawija wartość do przedziału [0, 1).
@inline(__always)
func wrapUnit(_ value: Double) -> Double {
    let result = value - floor(value)
    return result < 0 ? result + 1 : result
}
