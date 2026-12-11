import Foundation

struct WidgetSnap: Equatable {
    var center: CGPoint
    var verticalGuide: CGFloat?
    var horizontalGuide: CGFloat?

    static func resolve(_ moving: CGRect, near neighbors: [CGRect], tolerance: CGFloat = 12) -> Self {
        var result = Self(center: CGPoint(x: moving.midX, y: moving.midY))
        let vertical = neighbors
            .filter { moving.maxY <= $0.minY || $0.maxY <= moving.minY }
            .flatMap { matches(moving.minX, moving.midX, moving.maxX, to: ($0.minX, $0.midX, $0.maxX)) }
        let horizontal = neighbors
            .filter { moving.maxX <= $0.minX || $0.maxX <= moving.minX }
            .flatMap { matches(moving.minY, moving.midY, moving.maxY, to: ($0.minY, $0.midY, $0.maxY)) }

        if let nearest = closest(vertical, tolerance: tolerance) {
            result.center.x += nearest.offset
            result.verticalGuide = nearest.line
        }
        if let nearest = closest(horizontal, tolerance: tolerance) {
            result.center.y += nearest.offset
            result.horizontalGuide = nearest.line
        }
        // Dwie niezależne prowadnice nie powinny razem zasłonić sąsiedniego widżetu.
        let adjusted = moving.offsetBy(dx: result.center.x - moving.midX, dy: result.center.y - moving.midY)
        if neighbors.contains(where: { $0.intersects(adjusted) && !$0.intersects(moving) }) {
            return Self(center: CGPoint(x: moving.midX, y: moving.midY))
        }
        return result
    }

    private typealias Match = (offset: CGFloat, line: CGFloat)

    private static func matches(_ low: CGFloat, _ mid: CGFloat, _ high: CGFloat,
                                to target: (CGFloat, CGFloat, CGFloat)) -> [Match] {
        [(target.1 - mid, target.1), (target.0 - low, target.0), (target.2 - high, target.2)]
    }

    private static func closest(_ matches: [Match], tolerance: CGFloat) -> Match? {
        matches.min { abs($0.offset) < abs($1.offset) }
            .flatMap { abs($0.offset) <= tolerance ? $0 : nil }
    }
}
